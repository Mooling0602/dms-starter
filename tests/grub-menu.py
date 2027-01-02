"""Exercise the installer on temporary native menus, never on the ESP."""

import json
import subprocess
import sys
from pathlib import Path


renderer, manifests, checker, output = map(Path, sys.argv[1:])
system = Path.cwd() / 'system'
manifest = Path('manifest.json')
config = Path('grub.cfg')
begin = '# BEGIN current boot profiles\n'
end = '# END current boot profiles\n'
prefix = 'set timeout=5\n'
history = 'submenu "History" {\nmenuentry "Previous" {\n  echo old\n}\n}\n'


def native(name):
    target = system if name is None else system / 'specialisation' / name
    target.mkdir(parents=True, exist_ok=True)
    (target / 'init').touch()
    return (f'menuentry "NixOS" --class nixos {{\n  search --fs-uuid --set=root disk\n'
            f'  linux /kernels/linux init={target}/init quiet\n'
            '  initrd /kernels/initrd /kernels/secrets\n}\n\n')


def render(profiles, original, *, reject=False):
    manifest.write_text(json.dumps(profiles))
    config.write_text(original)
    run = subprocess.run([sys.executable, renderer, manifest, system, config, checker],
                         text=True, capture_output=True)
    result = config.read_text()
    if reject:
        assert run.returncode != 0 and 'native GRUB menu intact' in run.stderr, run.stderr
        assert result == original
    else:
        assert run.returncode == 0, run.stderr
        assert result.startswith(prefix) and result.endswith(history)
        subprocess.run([checker, config], check=True)
    return result


cases = json.loads(manifests.read_text())
cases['mixed'] = [cases['both'][0], cases['desktops'][1]]
for mode, profiles in cases.items():
    # Native titles and order deliberately do not distinguish the targets.
    entries = [native(v['specialisation']) for p in profiles for v in p['variants']]
    current = '\n' + ''.join(reversed(entries))
    result = render(profiles, prefix + begin + current + end + history)
    shortcuts, recovery = result.split('submenu "Native NixOS entries"')
    assert current in recovery and 'save_env' not in recovery
    assert 'boot-last' not in result and 'None' not in result
    assert shortcuts.count('menuentry ') == len(entries)
    assert shortcuts.count('submenu ') == {'both': 2, 'mixed': 1}.get(mode, 0)
    assert shortcuts.count('save_env ') == len(entries)
    for entry in entries:
        assert shortcuts.count(entry.split('{\n', 1)[1].split('}\n')[0]) == 1
    if mode == 'gpus':
        assert 'last_desktop' not in shortcuts and 'desktop-' not in shortcuts
        assert 'save_env last_gpu_noctalia;' in shortcuts
        assert 'set default=gpu-NVIDIA' in shortcuts
    else:
        assert 'set default=desktop-noctalia' in shortcuts
    if mode == 'desktops':
        assert 'gpu_' not in shortcuts
        assert 'save_env last_desktop;' in shortcuts
    if mode in ('desktops', 'mixed'):
        assert 'last_gpu_dms' not in shortcuts
        assert 'menuentry "DankMaterialShell" --id desktop-dms' in shortcuts
    if mode == 'both':
        assert 'save_env last_desktop last_gpu_noctalia;' in shortcuts
        assert 'save_env last_desktop last_gpu_dms;' in shortcuts
    (output / f'{mode}.cfg').write_text(result)

profiles = cases['both']
entries = [native(v['specialisation']) for p in profiles for v in p['variants']]
current = ''.join(entries)
original = prefix + begin + current + end + history
assert render(profiles, original.replace(begin, '    ' + begin).replace(end, '\t' + end)) == render(profiles, original)
for entry in entries:
    render(profiles, original.replace(entry, ''), reject=True)
for broken in [
    original.replace(begin, ''), original.replace(end, ''), begin + original, original + end,
    '    ' + begin + original, original + '\t' + end, original.replace(begin, 'echo ' + begin),
    original.replace(begin, end).replace(end + history, begin + history),
    original.replace(current, current + entries[0]),
    original.replace(current, current + native('unexpected')),
    original.replace('init=', 'init=/wrong init=', 1),
    original.replace('  initrd ', '  echo ', 1),
    original.replace('  linux ', '  linux /other init=/wrong\n  linux ', 1),
    original + 'if [\n',  # The real syntax checker must veto the replacement.
]:
    render(profiles, broken, reject=True)
render(profiles + [profiles[1]], original, reject=True)
render(profiles[:1], original, reject=True)
render([], original, reject=True)
