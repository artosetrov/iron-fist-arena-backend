#!/usr/bin/env python3
"""What a built Hexbound.app weighs, and which catalog folder each byte of Assets.car belongs to.

usage: app_size_report.py <App.app> <Assets.xcassets> <label> [OnDemandResources dir]
"""
import collections, json, os, subprocess, sys

app, catalog, label = sys.argv[1], sys.argv[2], sys.argv[3]
odr = sys.argv[4] if len(sys.argv) > 4 else None
MB = 1e6


def size(path):
    if os.path.isfile(path):
        return os.path.getsize(path)
    return sum(os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(path) for f in fs
               if not os.path.islink(os.path.join(d, f)))


folder = {}
for d, _, _ in os.walk(catalog):
    if d.endswith(('.imageset', '.dataset')):
        rel = os.path.relpath(d, catalog).split(os.sep)
        folder[rel[-1].rsplit('.', 1)[0]] = rel[0] if len(rel) > 1 else '(root)'

print(f'SIZE {label} app_total {size(app) / MB:.2f}')
kinds = collections.Counter()
for d, _, fs in os.walk(app):
    for f in fs:
        p = os.path.join(d, f)
        if os.path.islink(p):
            continue
        top = os.path.relpath(p, app).split(os.sep)[0]
        kind = top if f == 'Assets.car' or top in ('Hexbound', 'Frameworks', 'Deeds') else os.path.splitext(f)[1] or f
        kinds[kind] += os.path.getsize(p)
for k, v in kinds.most_common(14):
    print(f'SIZE {label} part {v / MB:8.2f} {k}')


def car_report(car, tag):
    info = json.loads(subprocess.check_output(['xcrun', 'assetutil', '--info', car]))
    scales = collections.Counter()
    for e in info:
        if e.get('SizeOnDisk'):
            scales[e.get('Scale')] += e['SizeOnDisk']
    print(f'SIZE {tag} scales ' + ' '.join(f'@{k}:{v / MB:.2f}' for k, v in sorted(scales.items(), key=str)))
    by_folder, by_kind, names = collections.Counter(), collections.Counter(), collections.Counter()
    for e in info:
        n, s = e.get('Name'), e.get('SizeOnDisk')
        if not n or not s:
            continue
        by_folder[folder.get(n, '?')] += s
        by_kind[f"{e.get('AssetType')}/{e.get('Encoding')}/{e.get('Compression')}"] += s
        names[n] += s
    print(f'SIZE {tag} car {size(car) / MB:.2f}')
    for k, v in by_folder.most_common(20):
        print(f'SIZE {tag} folder {v / MB:8.2f} {k}')
    for k, v in by_kind.most_common(10):
        print(f'SIZE {tag} encoding {v / MB:8.2f} {k}')
    for k, v in names.most_common(30):
        print(f'SIZE {tag} asset {v / MB:8.2f} {k}')


car = os.path.join(app, 'Assets.car')
# The archive keeps every scale. Cut it down the way App Thinning would for an @3x iPhone.
thin = os.path.join(os.environ.get('RUNNER_TEMP', '/tmp'), 'thinned.car')
subprocess.check_call(['xcrun', 'assetutil', '--idiom', 'phone', '--scale', '3', '--display-gamut', 'p3',
                       '--output', thin, car])
for tag, path in ((label + ' all-scales', car), (label + ' 3x', thin)):
    car_report(path, tag)
saved = size(car) - size(thin)
print(f'SIZE {label} app_3x {(size(app) - saved) / MB:.2f}')
import shutil
shutil.copy(thin, car)  # so that the zip that follows is the @3x app

if odr and os.path.isdir(odr):
    print(f'SIZE {label} odr_total {size(odr) / MB:.2f}')
    for p in sorted(os.listdir(odr)):
        print(f'SIZE {label} pack {size(os.path.join(odr, p)) / MB:8.2f} {p}')
