"""Exercise the pinned NixOS menu writer and hook, never grub-install."""

import os
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path


normal, swapped, single = map(Path, sys.argv[1:])
output = Path(os.environ['out'])
image = Path('esp.img').resolve(strict=True)
esp = Path.cwd() / 'fixture/esp'
config = esp / 'grub/grub.cfg'
env = esp / 'grub/grubenv'


def prepare(wrapper):
    # Require the expected NixOS invocation. Only run the Perl writer and the
    # profile hook, never the original wrapper or the real EFI installer.
    text = wrapper.read_text()
    [(perl, writer, xml)] = re.findall(r'^(\S+/bin/perl) (\S+-install-grub.pl) (\S+-grub-config.xml) \$@$',
                                     text, re.M)
    _, hook = text.split('\ngrubDir=/boot/grub\n')
    assert '/boot/' not in hook and 'grub-install' not in hook
    Path('hook').write_text('set -e\ngrubDir="$PWD/esp/grub"\n' + hook)
    source = Path(writer).read_text()
    for old, new in [('/proc/self/mountinfo', 'mountinfo'), ('/nix/var/nix/profiles', 'profiles')]:
        assert old in source
        source = source.replace(old, new)
    Path('writer.pl').write_text(source)

    tree = ET.parse(xml)
    attrs = {node.get('name'): node[0] for node in tree.findall('./attrs/attr')}
    assert attrs['grub'].get('value') == '' and attrs['grubEfi'].get('value')
    assert attrs['useOSProber'].get('value') == 'false'
    assert attrs['extraPrepareConfig'].get('value') == ''
    for name in ('bootPath', 'efiSysMountPoint'):
        assert attrs[name].get('value') == '/boot'
        attrs[name].set('value', str(esp))
    attrs['grubEfi'].set('value', str(Path('recorder').resolve()))
    tree.write('config.xml', encoding='utf-8')
    return perl


def generation(number, base, desktops, *, incomplete=False):
    targets = [f'{base}-intel', f'{base}-nvidia']
    if desktops:
        other = 'dms' if base == 'noctalia' else 'noctalia'
        targets.extend([f'{other}-intel', f'{other}-nvidia'])
    system = Path(f'g{number}-{targets[0]}').absolute()
    for target in targets:
        path = Path(f'g{number}-{target}').absolute()
        path.mkdir()
        (path / 'init').touch()
        (path / 'nixos-version').write_text(f'test-{number}')
        (path / 'configuration-name').write_text('')
        (path / 'kernel-params').write_text(f'quiet test={path.name}')
        (path / 'kernel').symlink_to(os.environ['kernel'])
        if not incomplete or target != targets[-1]:
            (path / 'initrd').symlink_to(os.environ['initrd'])
        append = path / 'append-initrd-secrets'
        append.write_text('#!/bin/sh\nprintf marker > "$1"\n')
        append.chmod(0o755)
        if path == system:
            (system / 'specialisation').mkdir()
        else:
            (system / 'specialisation' / target).symlink_to(path)
    generation_link = Path(f'profiles/system-{number}-link')
    generation_link.symlink_to(system)
    # NixOS includes each link's modification date in the menu title.
    for link in [*(system / 'specialisation').iterdir(), generation_link]:
        os.utime(link, (1, 1), follow_symlinks=False)
    return system, targets


def check(number, wrapper, base, *, incomplete=False):
    system, targets = generation(number, base, wrapper != single, incomplete=incomplete)
    perl = prepare(wrapper)
    previous = env.read_bytes() if env.exists() else None
    subprocess.run([perl, 'writer.pl', 'config.xml', system], check=True)
    native = config.read_text()
    before, entries = native.split('# BEGIN current boot profiles\n')
    before = before.rstrip(' \t')
    current, history = entries.split('# END current boot profiles\n')
    assert 'search --set=drive1 --fs-uuid 1234-5678' in current
    assert history.startswith('submenu "NixOS - All configurations"')
    result = subprocess.run(['bash', 'hook', system], text=True, stderr=subprocess.PIPE)
    menu = config.read_text()
    subprocess.run(['grub-script-check', config], check=True)
    if previous is not None:
        assert env.read_bytes() == previous
    if incomplete:
        assert result.returncode and 'native GRUB menu intact' in result.stderr, result.stderr
        assert menu == native
        return
    assert result.returncode == 0, result.stderr
    assert menu.startswith(before) and menu.endswith(history)
    shortcuts, recovery = menu.split('submenu "Native NixOS entries"')
    assert current in recovery and 'save_env' not in recovery
    assert shortcuts.count('  linux ') == len(targets)
    for target in targets:
        name = f'g{number}-{target}'
        assert f'quiet test={name}\n' in shortcuts and f'/kernels/{name}-secrets\n' in shortcuts
    for name in re.findall(r'/kernels/([^\s]+)', menu):
        assert (esp / 'kernels' / name).stat().st_size > 0
    assert re.findall(r'^submenu "NixOS - Configuration (\d+) ', history, re.M) == [
        str(i) for i in range(number, 0, -1)]
    (output / f'g{number}.cfg').write_text(menu)


def main():
    Path('fixture').mkdir()
    os.chdir('fixture')
    esp.mkdir()
    Path('profiles').mkdir()
    Path('mountinfo').write_text(f'1 0 0:1 / {esp} rw - vfat {image} rw\n')
    recorder = Path('recorder/sbin/grub-install')
    recorder.parent.mkdir(parents=True)
    recorder.write_text('#!/bin/sh\nprintf "%s\\n" "$@" >> arguments\n')
    recorder.chmod(0o755)
    check(1, normal, 'noctalia')
    subprocess.run(['grub-editenv', env, 'set', 'last_desktop=dms', 'last_gpu_dms=Intel'], check=True)
    check(2, swapped, 'dms')
    check(3, single, 'noctalia')
    check(4, normal, 'noctalia')
    shutil.copytree(esp / 'kernels', output / 'kernels')
    check(5, normal, 'noctalia', incomplete=True)
    assert Path('arguments').read_text().splitlines() == [
        '--recheck', '--target=x86_64-efi', f'--boot-directory={esp}', f'--efi-directory={esp}',
        '--bootloader-id=NixOS-boot', '--no-nvram']


main()
