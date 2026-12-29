#!/usr/bin/env python3
"""The docker pack's edit plans (h9g docs/STANDARD.md §7.8): containers (in
place where docker can, else a re-create that keeps the old one; a compose
service's file or an Unraid template edited so the next deploy agrees),
networks, volumes and image tags. The shared part (Spec, Plan, sizes,
quoting, the command line) is h9g's lib/edit.py; this adds the kinds:

  dkedit.py values|plan container|network|volume|image [inputs]
  dkedit.py rollback container [inputs]

lib/edit.sh runs it ($EDIT_PY, which lib/dk.sh points here). Python 3.9+,
standard library only.
"""

import json
import os
import re
import shlex
import sys
import xml.etree.ElementTree as ET
from typing import Dict, List, Optional, Tuple

sys.path.insert(0, os.environ.get("HOMELAB_LIB") or os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                                                 "..", "..", "..", "lib"))
import edit as E  # noqa: E402
from edit import (  # noqa: E402  (h9g's lib/edit.py)
    IMAGE_RE, NAME_RE, NOTHING, Plan, Refused, Spec, fmt_num, fmt_size, parse_size, parse_yesno, q, read, read_json, same_ct,
    yesno)


# ------------------------------------------------------------------ docker containers

CT_FIELDS = [("name", "one"), ("image", "one"), ("command", "one"), ("entrypoint", "one"),
             ("restart", "one"), ("cpus", "one"), ("memory", "one"), ("publish", "list"),
             ("env", "list"), ("mount", "list"), ("net", "list"), ("label", "list"),
             ("hostname", "one"), ("run-as", "one"), ("device", "list"), ("cap-add", "list"),
             ("cap-drop", "list"), ("privileged", "one"), ("log-driver", "one"), ("log-opt", "list"),
             ("health-cmd", "one")]
IN_PLACE = {"name", "restart", "cpus", "memory", "net"}
COMPOSE_FIELDS = {f for f, _ in CT_FIELDS} - {"net"}
TEMPLATE_DIR = "/boot/config/plugins/dockerMan/templates-user"
UNRAID_ENV = {"TZ", "HOST_OS", "HOST_HOSTNAME", "HOST_CONTAINERNAME"}
RESTARTS = ("no", "always", "unless-stopped", "on-failure")
MOUNT_OPTS = {"ro", "rw", "z", "Z", "shared", "rshared", "slave", "rslave", "private", "rprivate", "nocopy"}

# HostConfig keys a re-create carries over (or that only hold defaults).
HC_KNOWN = {
    "Binds", "Mounts", "PortBindings", "RestartPolicy", "NetworkMode", "NanoCpus", "Memory", "MemorySwap",
    "Privileged", "CapAdd", "CapDrop", "Devices", "LogConfig", "CpuShares", "CpusetCpus", "CpusetMems",
    "CpuQuota", "CpuPeriod", "MemoryReservation", "MemorySwappiness", "OomKillDisable", "OomScoreAdj",
    "PidsLimit", "Dns", "DnsSearch", "DnsOptions", "ExtraHosts", "SecurityOpt", "Sysctls", "Ulimits",
    "ShmSize", "Tmpfs", "Init", "ReadonlyRootfs", "PidMode", "IpcMode", "UTSMode", "UsernsMode", "GroupAdd",
    "PublishAllPorts", "Runtime", "CgroupnsMode", "CgroupParent", "VolumesFrom", "AutoRemove",
    "DeviceRequests", "DeviceCgroupRules", "BlkioWeight",
    # defaults / not settings
    "ConsoleSize", "ContainerIDFile", "MaskedPaths", "ReadonlyPaths", "Isolation", "VolumeDriver",
    "Annotations",
}
CFG_KNOWN = {"Hostname", "Domainname", "User", "Env", "Cmd", "Entrypoint", "Image", "WorkingDir", "Labels",
             "Tty", "OpenStdin", "StopSignal", "StopTimeout", "ExposedPorts", "Healthcheck", "MacAddress",
             "Volumes", "AttachStdin", "AttachStdout", "AttachStderr", "StdinOnce", "ArgsEscaped", "OnBuild",
             "Shell"}


def _truthy(v) -> bool:
    return v not in (None, 0, "", [], {}, False)


class Container:
    """A container from `docker inspect` and its image's `docker image inspect`."""

    def __init__(self, c: dict, img: dict, owner: str = ""):
        self.c, self.img, self.owner = c, img or {}, owner
        self.cfg, self.hc = c.get("Config") or {}, c.get("HostConfig") or {}
        self.icfg = (self.img.get("Config") or {})
        self.name = (c.get("Name") or "").lstrip("/")
        self.running = bool((c.get("State") or {}).get("Running"))
        labels = self.cfg.get("Labels") or {}
        self.project = labels.get("com.docker.compose.project", "")
        self.service = labels.get("com.docker.compose.service", "")

    # -- what a re-create can't carry
    def unsupported(self) -> List[str]:
        out = [f"HostConfig.{k}" for k, v in self.hc.items() if k not in HC_KNOWN and _truthy(v)]
        out += [f"Config.{k}" for k, v in self.cfg.items() if k not in CFG_KNOWN and _truthy(v)]
        if self.hc.get("VolumeDriver"):
            out.append("HostConfig.VolumeDriver")
        for m in self.hc.get("Mounts") or []:
            vo = m.get("VolumeOptions") or {}
            if vo.get("DriverConfig") or vo.get("Labels") or vo.get("Subpath"):
                out.append(f"volume options on {m.get('Target')}")
        for r in self.hc.get("DeviceRequests") or []:
            if not (r.get("Count") == -1 and (r.get("Capabilities") or [["gpu"]]) == [["gpu"]]):
                out.append("HostConfig.DeviceRequests (other than --gpus all)")
        if self.hc.get("Links"):
            out.append("HostConfig.Links")
        return out

    # -- the form's values
    def hidden_label(self, k: str) -> bool:
        return (self.owner == "compose" and k.startswith("com.docker.compose.")) or \
            (self.owner == "template" and k.startswith("net.unraid.docker."))

    def now(self) -> Dict[str, object]:
        cfg, hc, icfg = self.cfg, self.hc, self.icfg
        ep, iep = cfg.get("Entrypoint") or [], icfg.get("Entrypoint") or []
        cmd, icmd = cfg.get("Cmd") or [], icfg.get("Cmd") or []
        rp = hc.get("RestartPolicy") or {}
        ienv = set(icfg.get("Env") or [])
        env = [e for e in cfg.get("Env") or [] if e not in ienv
               and not (self.owner == "template" and e.split("=", 1)[0] in UNRAID_ENV)]
        ilabels = icfg.get("Labels") or {}
        labels = [f"{k}={v}" for k, v in sorted((cfg.get("Labels") or {}).items())
                  if ilabels.get(k) != v and not self.hidden_label(k)]
        hostname = cfg.get("Hostname", "")
        if hostname == (self.c.get("Id") or "")[:12] or hc.get("NetworkMode") == "host":
            hostname = ""
        user = cfg.get("User", "") if cfg.get("User", "") != icfg.get("User", "") else ""
        hc_test = (cfg.get("Healthcheck") or {}).get("Test") or []
        health = ""
        if cfg.get("Healthcheck") and cfg.get("Healthcheck") != icfg.get("Healthcheck"):
            if hc_test[:1] == ["CMD-SHELL"]:
                health = " ".join(hc_test[1:])
            elif hc_test[:1] == ["NONE"]:
                health = "none"
            elif hc_test[:1] == ["CMD"]:
                health = shlex.join(hc_test[1:])
        log = hc.get("LogConfig") or {}
        return {
            "name": self.name,
            "image": cfg.get("Image", ""),
            "command": shlex.join(cmd) if (cmd != icmd or ep != iep) else "",
            "entrypoint": shlex.join(ep) if ep != iep else "",
            "restart": rp.get("Name") or "no",
            "cpus": fmt_num((hc.get("NanoCpus") or 0) / 1e9),
            "memory": fmt_size(hc.get("Memory") or 0),
            "publish": self.ports(),
            "env": env,
            "mount": self.mounts(),
            "net": self.nets(),
            "label": labels,
            "hostname": hostname,
            "run-as": user,
            "device": [d["PathOnHost"] + ":" + d["PathInContainer"]
                       + ("" if d.get("CgroupPermissions", "rwm") in ("rwm", "") else ":" + d["CgroupPermissions"])
                       for d in hc.get("Devices") or []],
            "cap-add": list(hc.get("CapAdd") or []),
            "cap-drop": list(hc.get("CapDrop") or []),
            "privileged": yesno(hc.get("Privileged")),
            "log-driver": log.get("Type", ""),
            "log-opt": [f"{k}={v}" for k, v in sorted((log.get("Config") or {}).items())],
            "health-cmd": health,
        }

    def ports(self) -> List[str]:
        out = []
        for key, binds in sorted((self.hc.get("PortBindings") or {}).items()):
            port, _, proto = key.partition("/")
            suffix = "" if proto in ("", "tcp") else "/" + proto
            for b in binds or [{}]:
                hip, hp = b.get("HostIp", ""), b.get("HostPort", "")
                if hip:
                    hip = f"[{hip}]" if ":" in hip else hip
                    out.append(f"{hip}:{hp}:{port}{suffix}")
                else:
                    out.append(f"{hp}:{port}{suffix}" if hp else f"{port}{suffix}")
        return out

    def mounts(self) -> List[str]:
        out = []
        for m in self.c.get("Mounts") or []:
            t = m.get("Type")
            if t not in ("bind", "volume"):
                continue
            src = m.get("Source") if t == "bind" else m.get("Name")
            opts = [] if m.get("RW", True) else ["ro"]
            prop = m.get("Propagation") or ""
            if prop and prop != "rprivate":
                opts.append(prop)
            keep = ("z", "Z", "nocopy") if t == "bind" else ("nocopy",)   # volumes always report z
            opts += [z for z in (m.get("Mode") or "").split(",") if z in keep]
            out.append(f"{src}:{m.get('Destination')}" + (":" + ",".join(opts) if opts else ""))
        return out

    def nets(self) -> List[str]:
        mode = self.hc.get("NetworkMode") or ""
        if mode in ("host", "none") or mode.startswith("container:"):
            return [mode]
        nets = (self.c.get("NetworkSettings") or {}).get("Networks") or {}
        first = "bridge" if mode == "default" else mode
        names = sorted(nets, key=lambda n: (n != first, n))
        out = []
        for n in names:
            fixed = ((nets[n] or {}).get("IPAMConfig") or {}).get("IPv4Address", "")
            out.append(f"{n}:{fixed}" if fixed else n)
        return out

    def aliases(self, net: str) -> List[str]:
        nets = (self.c.get("NetworkSettings") or {}).get("Networks") or {}
        skip = {(self.c.get("Id") or "")[:12], self.name}
        return [a for a in ((nets.get(net) or {}).get("Aliases") or []) if a not in skip]

    # -- docker create arguments for these values (all fields, plus what isn't in the form)
    def create_args(self, v: Dict[str, object], name: str) -> List[str]:
        cfg, hc, icfg = self.cfg, self.hc, self.icfg
        a = ["--name", name]
        # form fields
        if v["hostname"]:
            a += ["--hostname", v["hostname"]]
        if v["run-as"]:
            a += ["--user", v["run-as"]]
        restart = v["restart"]
        rp = hc.get("RestartPolicy") or {}
        if restart == "on-failure" and rp.get("Name") == "on-failure" and rp.get("MaximumRetryCount"):
            restart = f"on-failure:{rp['MaximumRetryCount']}"
        if restart and restart != "no":
            a += ["--restart", restart]
        if v["cpus"]:
            a += ["--cpus", v["cpus"]]
        if v["memory"]:
            mem = parse_size(v["memory"], "memory")
            a += ["--memory", str(mem)]
            swap = hc.get("MemorySwap") or 0
            old = hc.get("Memory") or 0
            if swap == -1:
                a += ["--memory-swap", "-1"]
            elif swap == old:                       # no swap beyond the limit
                a += ["--memory-swap", str(mem)]
            elif swap and swap != 2 * old:          # 2x is Docker's own default
                a += ["--memory-swap", str(max(swap, mem))]
        for p in v["publish"]:
            a += ["--publish", p]
        for e in v["env"]:
            a += ["--env", e]
        if self.owner == "template":
            a += [f"--env={e}" for e in cfg.get("Env") or [] if e.split("=", 1)[0] in UNRAID_ENV
                  and not any(x.split("=", 1)[0] == e.split("=", 1)[0] for x in v["env"])]
        for m in v["mount"]:
            a += ["--volume", m]
        for l in v["label"]:
            a += ["--label", l]
        a += [f"--label={k}={val}" for k, val in sorted((cfg.get("Labels") or {}).items()) if self.hidden_label(k)]
        for d in v["device"]:
            a += ["--device", d]
        for c in v["cap-add"]:
            a += ["--cap-add", c]
        for c in v["cap-drop"]:
            a += ["--cap-drop", c]
        if v["privileged"] == "yes":
            a.append("--privileged")
        if v["log-driver"]:
            a += ["--log-driver", v["log-driver"]]
        for o in v["log-opt"]:
            a += ["--log-opt", o]
        if v["health-cmd"] == "none":
            a.append("--no-healthcheck")
        elif v["health-cmd"]:
            a += ["--health-cmd", v["health-cmd"]]
        if v["health-cmd"] and v["health-cmd"] != "none":
            h = cfg.get("Healthcheck") or {}
            for key, flag in (("Interval", "--health-interval"), ("Timeout", "--health-timeout"),
                              ("StartPeriod", "--health-start-period")):
                if h.get(key):
                    a += [flag, f"{h[key] // 1000000}ms"]
            if h.get("Retries"):
                a += ["--health-retries", str(h["Retries"])]
        nets = v["net"]
        if nets:
            first, _, ip = nets[0].partition(":") if not nets[0].startswith("container:") else (nets[0], "", "")
            a += ["--network", first]
            if ip:
                a += ["--ip", ip]
            for al in self.aliases(first):
                a += ["--network-alias", al]
        # carried, not in the form
        if cfg.get("Domainname"):
            a += ["--domainname", cfg["Domainname"]]
        if cfg.get("WorkingDir") and cfg.get("WorkingDir") != icfg.get("WorkingDir"):
            a += ["--workdir", cfg["WorkingDir"]]
        if cfg.get("Tty"):
            a.append("--tty")
        if cfg.get("OpenStdin"):
            a.append("--interactive")
        if cfg.get("StopSignal") and cfg.get("StopSignal") != icfg.get("StopSignal"):
            a += ["--stop-signal", cfg["StopSignal"]]
        if cfg.get("StopTimeout") is not None:
            a += ["--stop-timeout", str(cfg["StopTimeout"])]
        if cfg.get("MacAddress"):
            a += ["--mac-address", cfg["MacAddress"]]
        published = {p.split("/")[0].split(":")[-1] for p in v["publish"]}
        for port in sorted(cfg.get("ExposedPorts") or {}):
            if port not in (icfg.get("ExposedPorts") or {}) and port.split("/")[0] not in published:
                a += ["--expose", port]
        for key, flag in (("CpuShares", "--cpu-shares"), ("CpusetCpus", "--cpuset-cpus"),
                          ("CpusetMems", "--cpuset-mems"), ("CpuQuota", "--cpu-quota"),
                          ("CpuPeriod", "--cpu-period"), ("MemoryReservation", "--memory-reservation"),
                          ("OomScoreAdj", "--oom-score-adj"), ("BlkioWeight", "--blkio-weight"),
                          ("CgroupParent", "--cgroup-parent"), ("PidMode", "--pid"), ("UTSMode", "--uts"),
                          ("UsernsMode", "--userns")):
            if _truthy(hc.get(key)):
                a += [flag, str(hc[key])]
        if hc.get("MemorySwappiness") not in (None, -1):
            a += ["--memory-swappiness", str(hc["MemorySwappiness"])]
        if hc.get("PidsLimit") and hc["PidsLimit"] > 0:
            a += ["--pids-limit", str(hc["PidsLimit"])]
        if hc.get("OomKillDisable"):
            a.append("--oom-kill-disable")
        for key, flag in (("Dns", "--dns"), ("DnsSearch", "--dns-search"), ("DnsOptions", "--dns-option"),
                          ("ExtraHosts", "--add-host"), ("SecurityOpt", "--security-opt"),
                          ("GroupAdd", "--group-add"), ("VolumesFrom", "--volumes-from"),
                          ("DeviceCgroupRules", "--device-cgroup-rule")):
            for x in hc.get(key) or []:
                a += [flag, x]
        for k, val in sorted((hc.get("Sysctls") or {}).items()):
            a += ["--sysctl", f"{k}={val}"]
        for u in hc.get("Ulimits") or []:
            a += ["--ulimit", f"{u['Name']}={u['Soft']}:{u['Hard']}"]
        if hc.get("ShmSize") and hc["ShmSize"] != 67108864:
            a += ["--shm-size", str(hc["ShmSize"])]
        for dst, opts in sorted((hc.get("Tmpfs") or {}).items()):
            a += ["--tmpfs", f"{dst}:{opts}" if opts else dst]
        for m in hc.get("Mounts") or []:
            if m.get("Type") == "tmpfs":
                spec = f"type=tmpfs,destination={m['Target']}"
                size = (m.get("TmpfsOptions") or {}).get("SizeBytes")
                if size:
                    spec += f",tmpfs-size={size}"
                a += ["--mount", spec]
        if hc.get("Init"):
            a.append("--init")
        if hc.get("ReadonlyRootfs"):
            a.append("--read-only")
        if hc.get("IpcMode") not in (None, "", "private", "shareable"):
            a += ["--ipc", hc["IpcMode"]]
        if hc.get("Runtime") not in (None, "", "runc"):
            a += ["--runtime", hc["Runtime"]]
        if hc.get("CgroupnsMode") not in (None, "", "private"):
            a += ["--cgroupns", hc["CgroupnsMode"]]
        if hc.get("PublishAllPorts"):
            a.append("--publish-all")
        if hc.get("AutoRemove"):
            a.append("--rm")
        if hc.get("DeviceRequests"):
            a += ["--gpus", "all"]
        # the image, its entrypoint and command
        ep = shlex.split(v["entrypoint"]) if v["entrypoint"] else []
        cmd = shlex.split(v["command"]) if v["command"] else []
        if ep:
            a += ["--entrypoint", ep[0]]
            cmd = ep[1:] + cmd
        a.append(v["image"])
        return a + cmd


def check_container(flag: str, value, owner: str) -> None:
    """Strict checks for values that docker parses itself."""
    items = value if isinstance(value, list) else [value]
    for x in items:
        if flag == "name" and not NAME_RE.match(x):
            raise Refused(f"--name must be letters, digits, _ . - : {x}")
        if flag == "image" and not IMAGE_RE.match(x):
            raise Refused(f"--image must be an image reference like nginx:1.27: {x}")
        if flag == "restart" and x not in RESTARTS:
            raise Refused(f"--restart must be one of {', '.join(RESTARTS)}: {x}")
        if flag == "cpus" and x and not re.fullmatch(r"\d+(\.\d+)?", x):
            raise Refused(f"--cpus must be a number like 1.5: {x}")
        if flag == "memory" and x:
            parse_size(x, "memory")
        if flag == "publish" and not re.fullmatch(
                r"(?:(?:\[[0-9A-Fa-f:]+\]|[0-9.]+):)?(?:\d{0,5}(?:-\d+)?:)?\d+(?:-\d+)?(?:/(?:tcp|udp|sctp))?", x):
            raise Refused(f"--publish must look like 8080:80, 127.0.0.1:8080:80 or 53:53/udp: {x}")
        if flag == "env" and not re.match(r"^[A-Za-z_][A-Za-z0-9_.-]*=", x):
            raise Refused(f"--env must be KEY=VALUE: {x}")
        if flag == "label" and not re.match(r"^[A-Za-z0-9][A-Za-z0-9_./-]*=", x):
            raise Refused(f"--label must be key=value: {x}")
        if flag in ("log-opt",) and not re.match(r"^[A-Za-z0-9_.-]+=", x):
            raise Refused(f"--{flag} must be key=value: {x}")
        if flag == "mount":
            parts = x.split(":")
            if len(parts) not in (2, 3) or not parts[1].startswith("/") or \
                    not (parts[0].startswith("/") or NAME_RE.match(parts[0])) or \
                    (len(parts) == 3 and not set(parts[2].split(",")) <= MOUNT_OPTS):
                raise Refused(f"--mount must be SOURCE:/path[:ro] (SOURCE a volume name or an absolute path): {x}")
        if flag == "net" and not (x in ("host", "none") or x.startswith("container:")
                                  or re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]*(:[0-9A-Fa-f.:]+)?", x)):
            raise Refused(f"--net must be NETWORK or NETWORK:IP: {x}")
        if flag == "device" and not re.fullmatch(r"/[^:]+(:/[^:]+)?(:[rwm]+)?", x):
            raise Refused(f"--device must be /dev/HOST[:/dev/CONTAINER][:rwm]: {x}")
        if flag in ("cap-add", "cap-drop") and not re.fullmatch(r"[A-Z_]+", x):
            raise Refused(f"--{flag} must be a capability like NET_ADMIN: {x}")
        if flag == "privileged" and x not in ("yes", "no"):
            raise Refused(f"--privileged must be yes or no: {x}")
        if flag == "log-driver" and x and not NAME_RE.match(x):
            raise Refused(f"--log-driver must be a driver name like json-file: {x}")
        if flag == "hostname" and x and not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9.-]*", x):
            raise Refused(f"--hostname must be a host name: {x}")
        if flag == "run-as" and x and not re.fullmatch(r"[A-Za-z0-9_.-]+(:[A-Za-z0-9_.-]+)?", x):
            raise Refused(f"--run-as must be USER or UID[:GID]: {x}")
        if flag in ("command", "entrypoint", "health-cmd") and x:
            try:
                shlex.split(x)
            except ValueError as exc:
                raise Refused(f"--{flag}: {exc}")
    if flag == "net" and isinstance(value, list) and len(value) > 1 and \
            any(x in ("host", "none") or x.startswith("container:") for x in value):
        raise Refused("--net host, none or container: can't be combined with other networks")




def container_owner(args) -> str:
    if args.template:
        return "template"
    if args.compose_file:
        return "compose"
    return ""


def container_spec(ct: Container) -> Spec:
    fields = CT_FIELDS if ct.owner != "compose" else [f for f in CT_FIELDS if f[0] in COMPOSE_FIELDS]
    notes = []
    if ct.owner == "compose":
        notes.append(f"compose project {ct.project}, service {ct.service}: changes go into its compose file "
                     "and `docker compose up` re-creates it; its networks are edited in the file (stack edit)")
    if ct.owner == "template":
        notes.append("the Unraid web UI manages it: changes go into its template too, so the web UI agrees")
    bad = ct.unsupported()
    if bad:
        notes.append("a re-create can't carry " + ", ".join(bad) + ": only in-place changes (name, restart, "
                     "cpus, memory, networks) are possible")
    return Spec(fields, ct.now(), notes, ["drop"])


def plan_container(args, want) -> int:
    c = (read_json(args.inspect, []) or [{}])[0]
    img = (read_json(args.image, []) or [{}])[0]
    ct = Container(c, img, container_owner(args))
    spec = container_spec(ct)
    if args.mode == "values":
        print(spec.values())
        return 0
    ch = spec.wanted(want, same_ct)
    for f, v in ch.items():
        check_container(f, v, ct.owner)
    now = spec.now
    if args.recreate and not ch:
        return plan_recreate(args, ct, now)
    if not ch:
        print(f"'{ct.name}' already has these settings.")
        return NOTHING
    new = dict(now)
    new.update(ch)
    plan = Plan()
    for f, v in ch.items():
        plan.change(f, now.get(f), v)
    drop = [m for m in now["mount"] if m not in new["mount"]
            and m.split(":")[1] not in {x.split(":")[1] for x in new["mount"]}]
    if drop and not args.drop:
        raise Refused(f"--mount: this removes {', '.join(drop)} from the container: pass --drop if that is meant")
    if ct.owner == "compose":
        return compose_plan(args, ct, ch, now, plan)
    template = None
    if ct.owner == "template":
        template = template_apply(read(args.template), ch, now, ct)
    if set(ch) <= IN_PLACE and not ("cpus" in ch and not ch["cpus"]) and not ("memory" in ch and not ch["memory"]) \
            and not any(x in ("host", "none") or x.startswith("container:") for x in now["net"] + new["net"]):
        in_place(plan, ct, ch, now, new)
    else:
        bad = ct.unsupported()
        if bad:
            raise Refused(f"--{next(iter(ch))}: this needs a re-create, which can't carry {', '.join(bad)}")
        recreate(plan, ct, new, args)
    if template is not None:
        tpath = f"{TEMPLATE_DIR}/my-{ct.name}.xml"
        newpath = f"{TEMPLATE_DIR}/my-{new['name']}.xml"
        plan.write_file(newpath if newpath == tpath else tpath, read(args.template), template, what="the template")
        if newpath != tpath:
            plan.run(f"mv {q(tpath)} {q(newpath)}")
            auto = "/var/lib/docker/unraid-autostart"
            plan.run(f"[ ! -f {auto} ] || {{ awk -v o={q(ct.name)} -v n={q(new['name'])} "
                     f"'$1 == o {{ $1 = n }} 1' {auto} > {auto}.homelab-new && mv {auto}.homelab-new {auto}; }}")
    plan.emit(args.script, f"Edit container '{ct.name}':")
    return 0


def plan_recreate(args, ct: Container, now) -> int:
    """The same settings on the image its tag names now (containers recreate)."""
    bad = ct.unsupported()
    if bad:
        raise Refused(f"'{ct.name}' can't be re-created here: a re-create can't carry {', '.join(bad)}")
    image = now["image"]
    if image.startswith("sha256:"):
        raise Refused(f"'{ct.name}' was made from an image with no name ({image[:19]}): set one with edit --image")
    plan = Plan()
    recreate(plan, ct, now, args)
    plan.how = f"Re-create on {image} as it is here now, with the same settings:"
    plan.emit(args.script, f"Re-create container '{ct.name}':")
    return 0


def in_place(plan: Plan, ct: Container, ch, now, new) -> None:
    plan.how = "In place (no re-create):"
    name = ct.name
    upd = []
    if "restart" in ch:
        upd += ["--restart", ch["restart"]]
    if "cpus" in ch:
        upd += ["--cpus", ch["cpus"]]
    if "memory" in ch:
        mem = str(parse_size(ch["memory"], "memory"))
        upd += ["--memory", mem, "--memory-swap", mem if (ct.hc.get("MemorySwap") or 0) != -1 else "-1"]
    if upd:
        plan.run("docker update " + " ".join(q(x) for x in upd) + f" {q(name)} >/dev/null")
    if "net" in ch:
        old = {n.split(":", 1)[0]: n for n in now["net"]}
        want = {n.split(":", 1)[0]: n for n in new["net"]}
        for n, item in old.items():
            if n not in want or want[n] != item:
                plan.run(f"docker network disconnect {q(n)} {q(name)}")
        for n, item in want.items():
            if n not in old or old[n] != item:
                ip = item.split(":", 1)[1] if ":" in item else ""
                al = "".join(f" --alias {q(a)}" for a in ct.aliases(n))
                plan.run(f"docker network connect{' --ip ' + q(ip) if ip else ''}{al} {q(n)} {q(name)}")
        lost = [n for n in old if n in want and ":" not in old[n] and old[n] != want[n]]
        if lost:
            plan.notes.append(f"the address on {', '.join(lost)} changes")
    if "name" in ch:
        plan.run(f"docker rename {q(name)} {q(ch['name'])}")


def recreate(plan: Plan, ct: Container, new, args) -> None:
    old, name = ct.name, new["name"]
    tmp, keep = f"{old}-homelab-new", f"{old}-homelab-old"
    rp = (ct.hc.get("RestartPolicy") or {}).get("Name") or "no"
    plan.how = "Re-create (Docker can't change these in place):"
    lost = []
    if any(":" not in n for n in new["net"] if n not in ("host", "none")):
        lost.append("addresses that aren't fixed (net NAME:IP) may change")
    lost.append(f"it is stopped for the swap; the old one stays as '{keep}' (stopped) until the next edit"
                f" (container rollback {name} puts it back)")
    plan.notes += lost
    create = "docker create " + " ".join(q(x) for x in ct.create_args(new, tmp))
    if name != old:
        plan.run(f"! docker inspect -f . {q(name)} >/dev/null 2>&1", f"fail {q(f'a container named {name} exists')}",
                 show=False)
    plan.run(f"docker rm -f {q(tmp)} >/dev/null 2>&1; {create} >/dev/null", f"fail {q('docker create failed (above): nothing changed')}")
    plan.shown[-1] = create.replace(q(tmp), q(name), 1)
    undo_new = f"docker rm -f {q(tmp)} >/dev/null 2>&1; fail {q('could not attach its networks: nothing changed')}"
    for n in new["net"][1:]:
        net, _, ip = n.partition(":")
        al = "".join(f" --alias {q(a)}" for a in ct.aliases(net))
        plan.run(f"docker network connect{' --ip ' + q(ip) if ip else ''}{al} {q(net)} {q(tmp)}", undo_new)
    back = (f"docker rm -f {q(tmp)} {q(name)} >/dev/null 2>&1; docker rename {q(keep)} {q(old)} 2>/dev/null; "
            f"docker update --restart {q(rp)} {q(old)} >/dev/null; "
            + (f"docker start {q(old)} >/dev/null; " if ct.running else "")
            + f"fail {q('the new container did not start: the old one is back')}")
    plan.raw(f"if docker inspect -f . {q(keep)} >/dev/null 2>&1; then docker rm -f {q(keep)} >/dev/null || fail {q('could not remove the last kept ' + keep)}; fi")
    plan.shown.append(f"docker rm {q(keep)}   (if an earlier edit kept one)")
    if ct.running:
        plan.run(f"docker stop {q(old)} >/dev/null", f"docker rm -f {q(tmp)} >/dev/null 2>&1; fail {q('could not stop it: nothing changed')}")
    plan.run(f"docker update --restart no {q(old)} >/dev/null && docker rename {q(old)} {q(keep)}", back)
    plan.run(f"docker rename {q(tmp)} {q(name)}", back)
    if ct.running:
        plan.run(f"docker start {q(name)} >/dev/null", back)
    plan.raw(f"say {q(f're-created {name}; the old one is {keep}')}")


def rollback_container(args) -> int:
    """Swap a container and its kept -homelab-old (a re-create's way back)."""
    c = (read_json(args.inspect, []) or [{}])[0]
    kept = (read_json(args.kept, []) or [None])[0]
    ct = Container(c, {})
    if not kept:
        raise Refused(f"no '{ct.name}-homelab-old' to go back to")
    plan = Plan()
    name, keep, tmp = ct.name, f"{ct.name}-homelab-old", f"{ct.name}-homelab-swap"
    rp = (ct.hc.get("RestartPolicy") or {}).get("Name") or "no"
    plan.changes.append(f"'{keep}' becomes '{name}' again; the current one becomes '{keep}' (stopped)")
    plan.notes.append(f"restart policy of the restored one: {rp} (the current one's)")
    if ct.running:
        plan.run(f"docker stop {q(name)} >/dev/null")
    plan.run(f"docker update --restart no {q(name)} >/dev/null && docker rename {q(name)} {q(tmp)}")
    plan.run(f"docker rename {q(keep)} {q(name)} && docker update --restart {q(rp)} {q(name)} >/dev/null")
    plan.run(f"docker rename {q(tmp)} {q(keep)}")
    if ct.running:
        plan.run(f"docker start {q(name)} >/dev/null")
    plan.emit(args.script, f"Roll back container '{name}':")
    return 0


# ------------------------------------------------------------------ compose files

def _indent(line: str) -> int:
    return len(line) - len(line.lstrip(" "))


def _skip(line: str) -> bool:
    s = line.strip()
    return not s or s.startswith("#")


def service_body(lines: List[str], svc: str) -> Tuple[int, int, int]:
    """(first, end, indent) of a service's lines in a block-style compose file."""
    top = next((i for i, l in enumerate(lines) if re.match(r"^services\s*:\s*(#.*)?$", l.rstrip("\n"))), None)
    if top is None:
        raise Refused("the compose file has no block-style `services:`: edit it with stack edit")
    sind = None
    i = top + 1
    while i < len(lines):
        l = lines[i]
        if _skip(l):
            i += 1
            continue
        ind = _indent(l)
        if ind == 0:
            break
        sind = sind if sind is not None else ind
        if ind == sind:
            m = re.match(r"^\s*(['\"]?)([^'\":#]+)\1\s*:\s*(#.*)?$", l.rstrip("\n"))
            if m and m.group(2).strip() == svc:
                j = i + 1
                while j < len(lines) and (_skip(lines[j]) or _indent(lines[j]) > sind):
                    j += 1
                while j > i + 1 and _skip(lines[j - 1]):
                    j -= 1
                body = [x for x in lines[i + 1:j] if not _skip(x)]
                if not body:
                    raise Refused(f"service '{svc}' is empty in the compose file")
                return i + 1, j, _indent(body[0])
        i += 1
    raise Refused(f"service '{svc}' isn't written out in the compose file (anchors, extends or another file?): "
                  "edit it with stack edit")


def key_block(lines: List[str], first: int, end: int, kind: int, key: str) -> Optional[Tuple[int, int]]:
    for i in range(first, end):
        l = lines[i]
        if _skip(l) or _indent(l) != kind:
            continue
        if re.match(rf"^\s*['\"]?{re.escape(key)}['\"]?\s*:", l):
            j = i + 1
            while j < end and (_skip(lines[j]) or _indent(lines[j]) > kind
                               or (_indent(lines[j]) == kind and lines[j].lstrip().startswith("- "))):
                j += 1
            while j > i + 1 and _skip(lines[j - 1]):
                j -= 1
            return i, j
    return None


def _scalar(raw: str) -> str:
    raw = re.sub(r"\s+#.*$", "", raw.strip()) if not raw.strip().startswith(("'", '"')) else raw.strip()
    if raw.startswith('"'):
        try:
            return json.loads(raw)
        except ValueError:
            return raw.strip('"')
    if raw.startswith("'"):
        return raw[1:-1].replace("''", "'") if raw.endswith("'") else raw[1:]
    return raw


def parse_pairs(lines: List[str], start: int, end: int, sep_list: str = "=") -> Tuple[str, List[Tuple[str, str, str]]]:
    """A block map (`K: v`) or list (`- K=v`) -> (form, [(key, value, raw line)])."""
    head = lines[start]
    if re.match(r"^\s*['\"]?[^:]+['\"]?\s*:\s*\S", head) and not re.match(r"^\s*[^:]+:\s*(#.*)?$", head):
        raise Refused("written inline in the compose file: edit it with stack edit")
    out, form = [], ""
    for l in lines[start + 1:end]:
        if _skip(l):
            continue
        s = l.strip()
        if s.startswith("- "):
            form = form or "list"
            item = _scalar(s[2:])
            k, _, v = item.partition(sep_list)
            out.append((k, v, l))
        else:
            m = re.match(r"^(['\"]?)([^'\":]+)\1\s*:\s*(.*)$", s)
            if not m:
                raise Refused("a line the edit can't read in the compose file: edit it with stack edit")
            form = form or "map"
            out.append((m.group(2), "" if m.group(3) in ("", "null", "~") else _scalar(m.group(3)), l))
    return form or "map", out


def yaml_str(s: str, escape: bool = True) -> str:
    return json.dumps(s.replace("$", "$$") if escape else s)


def yaml_key(k: str) -> str:
    return k if re.fullmatch(r"[A-Za-z0-9_./-]+", k) else json.dumps(k)


def render(key: str, value, ind: int) -> List[str]:
    pad, sub = " " * ind, " " * (ind + 2)
    if isinstance(value, bool):
        return [f"{pad}{key}: {'true' if value else 'false'}\n"]
    if isinstance(value, list):
        if not value:
            return [f"{pad}{key}: []\n"]
        return [f"{pad}{key}:\n"] + [f"{sub}- {x if isinstance(x, str) and x.startswith(chr(34)) else yaml_str(str(x))}\n"
                                     for x in value]
    if isinstance(value, dict):
        out = [f"{pad}{key}:\n"]
        for k, v in value.items():
            out += render(yaml_key(k), v, ind + 2) if isinstance(v, (dict, list, bool)) else \
                [f"{sub}{yaml_key(k)}: {v if isinstance(v, str) and v.startswith(chr(34)) else yaml_str(str(v))}\n"]
        return out
    return [f"{pad}{key}: {value if isinstance(value, str) and value.startswith(chr(34)) else yaml_str(str(value))}\n"]


def set_key(lines: List[str], svc: str, key: str, value) -> List[str]:
    """Replace (or add, or with None remove) one key of a service."""
    first, end, kind = service_body(lines, svc)
    blk = key_block(lines, first, end, kind, key)
    new = [] if value is None else render(key, value, kind)
    if blk:
        return lines[:blk[0]] + new + lines[blk[1]:]
    return lines[:end] + new + lines[end:]


def merge_pairs(lines, svc, key, now_items: List[str], want_items: List[str], what: str):
    """environment / labels: apply only the keys that changed to the file's
    own block, keeping the others as written (${VAR} included)."""
    first, end, kind = service_body(lines, svc)
    blk = key_block(lines, first, end, kind, key)
    form, pairs = parse_pairs(lines, *blk) if blk else ("map", [])
    nowd = dict(x.split("=", 1) for x in now_items)
    wantd = dict(x.split("=", 1) for x in want_items)
    filed = {k for k, _, _ in pairs}
    for k in nowd:
        if k not in wantd and k not in filed:
            raise Refused(f"--{what}: {k} doesn't come from the service's {key} (env_file or .env?): "
                          "edit it with stack edit")
    entries = []
    for k, v, raw in pairs:
        if k not in wantd:
            continue                      # removed
        if wantd[k] != nowd.get(k):
            entries.append((k, wantd[k], None))
        else:
            entries.append((k, v, raw))
    for k, v in wantd.items():
        if k not in filed:
            entries.append((k, v, None))
    pad = " " * (kind + 2)
    body = [f"{' ' * kind}{key}:\n"] if entries else [f"{' ' * kind}{key}: {{}}\n" if form == "map" else f"{' ' * kind}{key}: []\n"]
    for k, v, raw in entries:
        if raw is not None:
            body.append(raw if raw.endswith("\n") else raw + "\n")
        elif form == "list":
            body.append(f"{pad}- {yaml_str(f'{k}={v}')}\n")
        else:
            body.append(f"{pad}{yaml_key(k)}: {yaml_str(v)}\n")
    if blk:
        return lines[:blk[0]] + body + lines[blk[1]:]
    return lines[:end] + body + lines[end:]


def compose_plan(args, ct: Container, ch, now, plan: Plan) -> int:
    files = [f for f in (args.compose_files or "").split(",") if f]
    if len(files) > 1:
        raise Refused(f"'{ct.name}' comes from several compose files ({', '.join(files)}): edit them with stack edit")
    text = read(args.compose_file)
    lines = text.splitlines(keepends=True)
    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    svc = ct.service
    for f, v in ch.items():
        if f == "name":
            lines = set_key(lines, svc, "container_name", v)
        elif f in ("image", "hostname", "restart"):
            lines = set_key(lines, svc, f, v or None)
        elif f == "run-as":
            lines = set_key(lines, svc, "user", v or None)
        elif f == "cpus":
            lines = set_key(lines, svc, "cpus", v or None)
        elif f == "memory":
            lines = set_key(lines, svc, "mem_limit", v or None)
        elif f in ("command", "entrypoint"):
            lines = set_key(lines, svc, f, [yaml_str(x) for x in shlex.split(v)] if v else None)
        elif f == "publish":
            lines = set_key(lines, svc, "ports", v if v else None)
        elif f == "mount":
            pre = ct.project + "_"
            lines = set_key(lines, svc, "volumes", [m[len(pre):] if m.startswith(pre) else m for m in v] or None)
        elif f == "device":
            lines = set_key(lines, svc, "devices", v or None)
        elif f == "cap-add":
            lines = set_key(lines, svc, "cap_add", v or None)
        elif f == "cap-drop":
            lines = set_key(lines, svc, "cap_drop", v or None)
        elif f == "privileged":
            lines = set_key(lines, svc, "privileged", True if v == "yes" else None)
        elif f in ("log-driver", "log-opt"):
            drv = ch.get("log-driver", now["log-driver"])
            opts = dict(x.split("=", 1) for x in ch.get("log-opt", now["log-opt"]))
            lines = set_key(lines, svc, "logging", {"driver": drv, **({"options": opts} if opts else {})})
        elif f == "health-cmd":
            if not v:
                lines = set_key(lines, svc, "healthcheck", None)
            elif v == "none":
                lines = set_key(lines, svc, "healthcheck", {"disable": True})
            else:
                h = ct.cfg.get("Healthcheck") or {}
                hc = {"test": ["CMD-SHELL", v]}
                for k, name in (("Interval", "interval"), ("Timeout", "timeout"), ("StartPeriod", "start_period")):
                    if h.get(k):
                        hc[name] = f"{h[k] // 1000000}ms"
                if h.get("Retries"):
                    hc["retries"] = str(h["Retries"])
                lines = set_key(lines, svc, "healthcheck", hc)
        elif f == "env":
            lines = merge_pairs(lines, svc, "environment", now["env"], v, "env")
        elif f == "label":
            lines = merge_pairs(lines, svc, "labels", now["label"], v, "label")
    new = "".join(lines)
    path = args.compose_path
    wd = args.compose_dir
    base = f"cd {q(wd)} && docker compose -p {q(ct.project)}"
    plan.how = f"Through its compose file ({path}); compose re-creates service '{svc}':"
    plan.write_file(path, text, new, validate=f"{base} -f {{}} config --quiet", what="the new compose file")
    plan.run(f"{base} -f {q(path)} up -d --no-deps {q(svc)}",
             f"cp -p {q(path + '.homelab-bak')} {q(path)}; {base} -f {q(path)} up -d --no-deps {q(svc)}; "
             f"fail {q('up failed (above): the old file is back')}")
    # as stack up: what was deployed is kept, so stack rollback goes back to before this edit
    plan.run(f"cd {q(wd)} && mkdir -p .homelab && rm -rf .homelab/previous && {{ [ ! -d .homelab/deployed ] || "
             f"mv .homelab/deployed .homelab/previous; }} && mkdir .homelab/deployed && cp {q(path)} .homelab/deployed/ "
             "&& { [ ! -f .env ] || cp .env .homelab/deployed/; }", "say 'could not record the deployed files'", show=False)
    plan.emit(args.script, f"Edit container '{ct.name}':")
    return 0


# ------------------------------------------------------------------ Unraid templates

EXTRA_FLAGS = {"entrypoint": ["--entrypoint"], "hostname": ["--hostname", "-h"], "run-as": ["--user", "-u"],
               "restart": ["--restart"], "cpus": ["--cpus"], "memory": ["--memory", "-m", "--memory-swap"],
               "cap-add": ["--cap-add"], "cap-drop": ["--cap-drop"], "log-driver": ["--log-driver"],
               "log-opt": ["--log-opt"], "health-cmd": ["--health-cmd", "--no-healthcheck"]}
NO_VALUE = {"--no-healthcheck"}


def extra_params(text: str, field: str, value) -> str:
    try:
        toks = shlex.split(text or "")
    except ValueError:
        raise Refused(f"--{field}: the template's ExtraParams can't be read: edit it in the Unraid web UI")
    names = EXTRA_FLAGS[field]
    out, i = [], 0
    while i < len(toks):
        t = toks[i]
        name = t.split("=", 1)[0]
        if name in names:
            i += 1 if ("=" in t or name in NO_VALUE) else 2
            continue
        out.append(t)
        i += 1
    vals = value if isinstance(value, list) else ([value] if value else [])
    for v in vals:
        if field == "health-cmd" and v == "none":
            out.append("--no-healthcheck")
        elif field == "restart" and v == "no":
            continue
        elif field == "memory":
            out += [f"--memory={v}", f"--memory-swap={v}"]
        else:
            out.append(f"{names[0]}={v}")
    return shlex.join(out)


def _config(root, kind: str) -> List[ET.Element]:
    return [c for c in root.findall("Config") if c.get("Type") == kind]


def _new_config(root, kind: str, name: str, target: str, value: str, mode: str = "") -> None:
    el = ET.SubElement(root, "Config", {"Name": name, "Target": target, "Default": "", "Mode": mode,
                                        "Description": "", "Type": kind, "Display": "always",
                                        "Required": "false", "Mask": "false"})
    el.text = value
    el.tail = "\n  "


def _set_text(root, tag: str, value: str) -> None:
    el = root.find(tag)
    if el is None:
        el = ET.SubElement(root, tag)
        el.tail = "\n  "
    el.text = value


def template_apply(text: str, ch, now, ct: Container) -> str:
    try:
        root = ET.fromstring(text)
    except ET.ParseError as exc:
        raise Refused(f"the Unraid template can't be read ({exc}): edit it in the Unraid web UI")
    for f, v in ch.items():
        if f == "name":
            _set_text(root, "Name", v)
        elif f == "image":
            _set_text(root, "Repository", v)
        elif f == "command":
            _set_text(root, "PostArgs", v)
        elif f == "privileged":
            _set_text(root, "Privileged", "true" if v == "yes" else "false")
        elif f in EXTRA_FLAGS:
            el = root.find("ExtraParams")
            _set_text(root, "ExtraParams", extra_params(el.text if el is not None else "", f, v))
        elif f == "net":
            if len(v) > 1:
                raise Refused("--net: an Unraid template has one network: add more in the web UI (Post Arguments)")
            net, _, ip = (v[0] if v else "none").partition(":")
            _set_text(root, "Network", net)
            _set_text(root, "MyIP", ip)
        elif f == "publish":
            want = {}
            for p in v:
                m = re.fullmatch(r"(?:(\d+):)?(\d+)(?:/(tcp|udp))?", p)
                if not m:
                    raise Refused(f"--publish: a template port is HOST:CONTAINER[/udp]: {p}")
                want[(m.group(2), m.group(3) or "tcp")] = m.group(1) or m.group(2)
            for el in _config(root, "Port"):
                key = (el.get("Target"), el.get("Mode") or "tcp")
                if key in want:
                    el.text = want.pop(key)
                else:
                    root.remove(el)
            for (port, proto), host in want.items():
                _new_config(root, "Port", f"Port {port}", port, host, proto)
        elif f in ("env", "label"):
            kind = "Variable" if f == "env" else "Label"
            nowd = dict(x.split("=", 1) for x in now[f])
            wantd = dict(x.split("=", 1) for x in v)
            els = {el.get("Target"): el for el in _config(root, kind)}
            for k in nowd:
                if k not in wantd and k in els:
                    root.remove(els[k])
            for k, val in wantd.items():
                if nowd.get(k) == val:
                    continue
                if k in els:
                    els[k].text = val
                else:
                    _new_config(root, kind, k, k, val)
        elif f == "mount":
            want = {}
            for m in v:
                src, dst, *opt = m.split(":")
                want[dst] = (src, (opt[0] if opt else "rw"))
            for el in _config(root, "Path"):
                t = el.get("Target")
                if t in want:
                    el.text, mode = want.pop(t)
                    el.set("Mode", mode)
                else:
                    root.remove(el)
            for dst, (src, mode) in want.items():
                _new_config(root, "Path", dst, dst, src, mode)
        elif f == "device":
            for el in _config(root, "Device"):
                root.remove(el)
            for d in v:
                parts = d.split(":")
                if len(parts) > 1 and parts[1] != parts[0] or len(parts) > 2:
                    raise Refused(f"--device: a template device keeps its path: {d}")
                _new_config(root, "Device", parts[0], "", parts[0])
    body = ET.tostring(root, encoding="unicode")
    return '<?xml version="1.0"?>\n' + body + "\n"


# ------------------------------------------------------------------ networks

NET_FIELDS = [("name", "one"), ("driver", "one"), ("subnet", "one"), ("gateway", "one"), ("ip-range", "one"),
              ("parent", "one"), ("internal", "one"), ("attachable", "one"), ("label", "list"), ("opt", "list")]


def net_now(n: dict) -> Dict[str, object]:
    ipam = ((n.get("IPAM") or {}).get("Config") or [{}])
    first = ipam[0] if ipam else {}
    opts = dict(n.get("Options") or {})
    parent = opts.pop("parent", "")
    return {"name": n.get("Name", ""), "driver": n.get("Driver", ""), "subnet": first.get("Subnet", ""),
            "gateway": first.get("Gateway", ""), "ip-range": first.get("IPRange", ""), "parent": parent,
            "internal": yesno(n.get("Internal")), "attachable": yesno(n.get("Attachable")),
            "label": [f"{k}={v}" for k, v in sorted((n.get("Labels") or {}).items())],
            "opt": [f"{k}={v}" for k, v in sorted(opts.items())]}


def net_create(v) -> List[str]:
    a = ["docker", "network", "create", "--driver", v["driver"] or "bridge"]
    for k in ("subnet", "gateway", "ip-range"):
        if v[k]:
            a += [f"--{k}", v[k]]
    if v["parent"]:
        a += ["--opt", f"parent={v['parent']}"]
    if v["internal"] == "yes":
        a.append("--internal")
    if v["attachable"] == "yes":
        a.append("--attachable")
    for l in v["label"]:
        a += ["--label", l]
    for o in v["opt"]:
        a += ["--opt", o]
    return a + [v["name"]]


def _in_subnet(ip: str, subnet: str) -> bool:
    import ipaddress
    try:
        return ipaddress.ip_address(ip) in ipaddress.ip_network(subnet, strict=False)
    except ValueError:
        return False


def plan_network(args, want) -> int:
    n = (read_json(args.inspect, []) or [{}])[0]
    users = read_json(args.users, []) or []
    now = net_now(n)
    notes = []
    labels = n.get("Labels") or {}
    if "com.docker.compose.network" in labels:
        notes.append(f"compose project {labels.get('com.docker.compose.project')} owns it: edit its compose file (stack edit)")
    spec = Spec(NET_FIELDS, now, notes, ["drop"])
    if args.mode == "values":
        print(spec.values())
        return 0
    if now["name"] in ("bridge", "host", "none"):
        raise Refused(f"'{now['name']}' is one of Docker's own networks: it can't be changed")
    if "com.docker.compose.network" in labels:
        raise Refused(f"'{now['name']}' belongs to compose project {labels.get('com.docker.compose.project')}: "
                      "edit its compose file (stack edit)")
    ch = spec.wanted(want)
    if not ch:
        print(f"'{now['name']}' already has these settings.")
        return NOTHING
    for f, v in ch.items():
        for x in (v if isinstance(v, list) else [v]):
            if f in ("name", "parent") and x and not NAME_RE.match(x):
                raise Refused(f"--{f} must be letters, digits, _ . - : {x}")
            if f == "driver" and x not in ("bridge", "macvlan", "ipvlan", "overlay"):
                raise Refused(f"--driver must be bridge, macvlan, ipvlan or overlay: {x}")
            if f in ("subnet", "ip-range") and x and not re.fullmatch(r"[0-9A-Fa-f.:]+/\d+", x):
                raise Refused(f"--{f} must be a CIDR like 192.0.2.0/24: {x}")
            if f == "gateway" and x and not re.fullmatch(r"[0-9A-Fa-f.:]+", x):
                raise Refused(f"--gateway must be an IP address: {x}")
            if f in ("internal", "attachable"):
                parse_yesno(x, f)
            if f in ("label", "opt") and not re.match(r"^[A-Za-z0-9][A-Za-z0-9_./-]*=", x):
                raise Refused(f"--{f} must be key=value: {x}")
    new = dict(now)
    new.update(ch)
    plan = Plan()
    for f, v in ch.items():
        plan.change(f, now.get(f), v)
    name, old = new["name"], now["name"]
    plan.how = "Re-create (Docker can't change a network in place):"
    conns = []
    for c in users:
        cname = (c.get("Name") or "").lstrip("/")
        ep = ((c.get("NetworkSettings") or {}).get("Networks") or {}).get(old) or {}
        fixed = (ep.get("IPAMConfig") or {}).get("IPv4Address", "")
        aliases = [a for a in ep.get("Aliases") or [] if a not in (cname, (c.get("Id") or "")[:12])]
        if fixed and new["subnet"] and not _in_subnet(fixed, new["subnet"]):
            if not args.drop:
                raise Refused(f"--subnet: {cname}'s fixed address {fixed} isn't in {new['subnet']}: pass --drop to "
                              "reconnect it without a fixed address")
            plan.notes.append(f"{cname} loses its fixed address {fixed}")
            fixed = ""
        mode = (c.get("HostConfig") or {}).get("NetworkMode")
        if name != old and mode in (old, n.get("Id")):
            raise Refused(f"--name: it is {cname}'s main network, which Docker only changes by re-creating {cname}: "
                          f"give {cname} another first network (container edit {cname} --net ...) first")
        conns.append((cname, fixed, aliases))
    if conns:
        plan.notes.append("these lose the network for a moment and are reconnected: " + ", ".join(c[0] for c in conns))
    plan.notes.append("if a step fails, the old network is created again and they are reconnected")
    back = " ".join(q(x) for x in net_create(now))
    reconnect = lambda net: "; ".join(
        f"docker network connect{' --ip ' + q(ip) if ip else ''}{''.join(' --alias ' + q(a) for a in al)} {q(net)} {q(c)} >/dev/null 2>&1"
        for c, ip, al in conns) or ":"
    for c, _, _ in conns:
        plan.run(f"docker network disconnect -f {q(old)} {q(c)}")
    plan.run(f"docker network rm {q(old)} >/dev/null", f"{reconnect(old)}; fail {q('could not remove it: nothing changed')}")
    plan.run(" ".join(q(x) for x in net_create(new)) + " >/dev/null",
             f"{back} >/dev/null; {reconnect(old)}; fail {q('docker network create failed (above): the old network is back')}")
    plan.raw("failed=''")
    for c, ip, al in conns:
        plan.run(f"docker network connect{' --ip ' + q(ip) if ip else ''}{''.join(' --alias ' + q(a) for a in al)} "
                 f"{q(name)} {q(c)}", f"failed=\"$failed {c}\"")
    plan.raw("[ -z \"$failed\" ] || fail \"the network is changed, but these are not on it again:$failed\"")
    plan.emit(args.script, f"Edit network '{old}':")
    return 0


# ------------------------------------------------------------------ volumes

VOL_FIELDS = [("name", "one"), ("driver", "one"), ("label", "list"), ("opt", "list")]


def plan_volume(args, want) -> int:
    vol = (read_json(args.inspect, []) or [{}])[0]
    users = read_json(args.users, []) or []
    images = {i.get("Id"): i for i in (read_json(args.images, []) or [])}
    now = {"name": vol.get("Name", ""), "driver": vol.get("Driver", "local"),
           "label": [f"{k}={v}" for k, v in sorted((vol.get("Labels") or {}).items())],
           "opt": [f"{k}={v}" for k, v in sorted((vol.get("Options") or {}).items())]}
    notes = []
    if (vol.get("Labels") or {}).get("com.docker.compose.project"):
        notes.append("a compose project owns it: edit its compose file (stack edit)")
    spec = Spec(VOL_FIELDS, now, notes)
    if args.mode == "values":
        print(spec.values())
        return 0
    if (vol.get("Labels") or {}).get("com.docker.compose.project"):
        raise Refused(f"'{now['name']}' belongs to compose project {vol['Labels']['com.docker.compose.project']}: "
                      "edit its compose file (stack edit)")
    ch = spec.wanted(want)
    if not ch:
        print(f"'{now['name']}' already has these settings.")
        return NOTHING
    for f, v in ch.items():
        for x in (v if isinstance(v, list) else [v]):
            if f in ("name", "driver") and not NAME_RE.match(x):
                raise Refused(f"--{f} must be letters, digits, _ . - : {x}")
            if f in ("label", "opt") and not re.match(r"^[A-Za-z0-9][A-Za-z0-9_./-]*=", x):
                raise Refused(f"--{f} must be key=value: {x}")
    if not IMAGE_RE.match(args.copy_image or ""):
        raise Refused(f"--copy-image must be an image reference: {args.copy_image}")
    new = dict(now)
    new.update(ch)
    old, name = now["name"], new["name"]
    plan = Plan()
    for f, v in ch.items():
        plan.change(f, now.get(f), v)
    plan.how = "Re-create (Docker can't change a volume): its data is copied"
    keep = f"{old}-homelab-old"
    cts = []
    for c in users:
        owner = "compose" if ((c.get("Config") or {}).get("Labels") or {}).get("com.docker.compose.project") else ""
        ct = Container(c, images.get(c.get("Image")) or {}, owner)
        if owner:
            raise Refused(f"'{ct.name}' (compose project {ct.project}) uses it: edit the compose file (stack edit)")
        bad = ct.unsupported()
        if bad:
            raise Refused(f"'{ct.name}' uses it and can't be re-created here ({', '.join(bad)})")
        cts.append(ct)
    create = lambda v: " ".join(q(x) for x in ["docker", "volume", "create", "--driver", v["driver"]]
                                + sum((["--label", l] for l in v["label"]), [])
                                + sum((["--opt", o] for o in v["opt"]), []) + [v["name"]])
    copy = lambda a, b: (f"docker run --rm -v {q(a + ':/from:ro')} -v {q(b + ':/to')} {q(args.copy_image)} "
                         "sh -c 'cp -a /from/. /to/'")
    running = [ct for ct in cts if ct.running]
    if cts:
        plan.notes.append("these use it and are stopped, removed and created again unchanged (but for the volume): "
                          + ", ".join(ct.name for ct in cts))
    if name == old:
        plan.notes.append(f"its data is copied to '{keep}' first, kept as the way back")
    else:
        plan.notes.append(f"the old volume '{old}' is kept until you remove it")
    plan.notes.append("if a step fails, the containers are created again as they were, on the old volume")

    def made(ct, vol):
        v = dict(ct.now())
        v["mount"] = [(vol + m[len(old):]) if m.split(":")[0] == old else m for m in v["mount"]]
        out = ["docker create " + " ".join(q(x) for x in ct.create_args(v, ct.name)) + " >/dev/null"]
        for n in v["net"][1:]:
            net, _, ip = n.partition(":")
            out.append(f"docker network connect{' --ip ' + q(ip) if ip else ''} {q(net)} {q(ct.name)}")
        if ct.running:
            out.append(f"docker start {q(ct.name)} >/dev/null")
        return out

    # restore: the containers as they were, on the old volume (its data back from the copy if it went).
    names = " ".join(q(ct.name) for ct in cts)
    restore = ["restore() {"]
    if cts:
        restore.append(f"  docker rm -f {names} >/dev/null 2>&1")
    if name == old:
        restore.append(f"  docker volume inspect {q(old)} >/dev/null 2>&1 || {{ {create(now)} >/dev/null && {copy(keep, old)}; }}")
    for ct in cts:
        restore += [f"  {c} 2>/dev/null" for c in made(ct, old)]
    restore.append('  fail "$1"\n}')
    plan.raw("\n".join(restore))
    for ct in running:
        plan.run(f"docker stop {q(ct.name)} >/dev/null")
    restart_all = "; ".join(f"docker start {q(ct.name)} >/dev/null 2>&1" for ct in running) or ":"
    if name == old:
        plan.run(f"docker volume create {q(keep)} >/dev/null && {copy(old, keep)}",
                 f"{restart_all}; fail {q('could not copy the data: nothing changed')}")
    else:
        plan.run(f"{create(new)} >/dev/null && {copy(old, name)}",
                 f"{restart_all}; fail {q('could not create or copy: nothing changed')}")
    for ct in cts:
        plan.run(f"docker rm {q(ct.name)} >/dev/null", f"restore {q('could not remove ' + ct.name + ': put back as it was')}")
    if name == old:
        plan.run(f"docker volume rm {q(old)} >/dev/null && {create(new)} >/dev/null && {copy(keep, name)}",
                 f"restore {q('could not re-create the volume: put back as it was')}")
    for ct in cts:
        for c in made(ct, name):
            plan.run(c, f"restore {q('could not create ' + ct.name + ' again (above): put back as it was')}")
    plan.emit(args.script, f"Edit volume '{old}':")
    return 0


# ------------------------------------------------------------------ images

def plan_image(args, want) -> int:
    img = (read_json(args.inspect, []) or [{}])[0]
    used = [u for u in read(args.users).split() if u]
    tags = sorted(img.get("RepoTags") or [])
    spec = Spec([("tag", "list")], {"tag": tags}, [], ["drop"])
    if args.mode == "values":
        print(spec.values())
        return 0
    ch = spec.wanted(want)
    if not ch:
        print("it already has these tags.")
        return NOTHING
    new = ch["tag"]
    for t in new:
        if not IMAGE_RE.match(t) or "@" in t:
            raise Refused(f"--tag must be a reference like repo/name:tag: {t}")
    if not new and used:
        raise Refused(f"--tag: {', '.join(used)} use it, so it keeps at least one tag")
    if not new and not args.drop:
        raise Refused("--tag: removing every tag deletes the image: pass --drop if that is meant")
    plan = Plan()
    plan.change("tag", tags, new)
    iid = img.get("Id", "")
    for t in new:
        if t not in tags:
            plan.run(f"docker tag {q(iid)} {q(t)}")
    for t in tags:
        if t not in new:
            plan.run(f"docker rmi {q(t)} >/dev/null")
    plan.emit(args.script, f"Edit image {iid[7:19]}:")
    return 0


# ------------------------------------------------------------------ main

def main(argv: List[str]) -> int:
    return E.run(argv, {"container": plan_container, "network": plan_network, "volume": plan_volume,
                        "image": plan_image}, OPTIONS, rollback=rollback_container, prog="dkedit.py")


OPTIONS = {o: {} for o in ("--inspect", "--image", "--images", "--users", "--kept", "--template", "--compose-file",
                           "--compose-path", "--compose-dir", "--compose-files")}
OPTIONS["--recreate"] = {"action": "store_true"}
OPTIONS.update({"--copy-image": {"default": "alpine:3.20"}, "--drop": {"action": "store_true"}})


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
