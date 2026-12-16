import os, re, shutil, subprocess, sys

src, dst = sys.argv[1], sys.argv[2]
shutil.rmtree(dst, ignore_errors=True)
shutil.copytree(src, dst, symlinks=True)
fw = os.path.join(dst, "Contents/Frameworks")
SEARCH = [os.environ.get("TN_WORK", "/tmp/tn-build") + "/wx-install/lib", os.environ.get("TN_WORK", "/tmp/tn-build") + "/deps-install/lib", "/opt/homebrew/lib"]

def deps(path):
    out = subprocess.run(["otool", "-L", path], capture_output=True, text=True).stdout.splitlines()[1:]
    return [l.strip().split(" (")[0] for l in out]

def system(p):
    return p.startswith("/usr/lib/") or p.startswith("/System/")

def resolve(dep, owner):
    if dep.startswith("@rpath/"):
        name = dep[7:]
        for d in SEARCH:
            if os.path.exists(os.path.join(d, name)):
                return os.path.realpath(os.path.join(d, name))
        return None
    if dep.startswith("@executable_path/../Frameworks/") or dep.startswith("@loader_path/"):
        return None  # already local
    if os.path.exists(dep):
        return os.path.realpath(dep)
    return None

queue = []
for root in ("Contents/MacOS/Tenacity", "Contents/modules/mod-script-pipe.so"):
    p = os.path.join(dst, root)
    if os.path.exists(p):
        queue.append(p)
queue += [os.path.join(fw, f) for f in os.listdir(fw) if f.endswith(".dylib")]
done = set()
while queue:
    p = queue.pop()
    if p in done:
        continue
    done.add(p)
    os.chmod(p, 0o755)
    for dep in deps(p):
        if system(dep):
            continue
        real = resolve(dep, p)
        if real is None:
            continue
        base = os.path.basename(real)
        target = os.path.join(fw, base)
        if not os.path.exists(target):
            shutil.copy2(real, target)
            os.chmod(target, 0o755)
            queue.append(target)
        subprocess.run(["install_name_tool", "-change", dep, "@executable_path/../Frameworks/" + base, p],
                       check=True, capture_output=True)
    if p.startswith(fw):
        base = os.path.basename(p)
        subprocess.run(["install_name_tool", "-id", "@executable_path/../Frameworks/" + base, p], capture_output=True)

# drop build-tree rpaths
for p in done:
    for line in subprocess.run(["otool", "-l", p], capture_output=True, text=True).stdout.splitlines():
        m = re.match(r"\s+path (\S+) \(offset", line)
        if m and (m.group(1).startswith("/tmp/") or m.group(1).startswith("/opt/")):
            subprocess.run(["install_name_tool", "-delete_rpath", m.group(1), p], capture_output=True)

# verify nothing points outside the bundle
bad = []
for p in done:
    for dep in deps(p):
        if not system(dep) and not dep.startswith("@executable_path/../Frameworks/") and not dep.startswith("@loader_path"):
            bad.append((p, dep))
print("bundled", len(os.listdir(fw)), "frameworks; unresolved:", bad[:10])
