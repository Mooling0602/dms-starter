"""Add desktop shortcuts to a freshly installed NixOS GRUB menu."""

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path


def current_entries(section):
    # Match only native Linux entries. Never infer a target from a translated
    # title, entry index or generation number. Keep the entire command body.
    entries = {}
    for body in re.findall(r'^menuentry [^\n]+ \{\n(.*?)^\}$', section, re.M | re.S):
        init = re.search(r'^ +linux \S+ init=(\S+)', body, re.M)
        if init and re.search(r'^ +initrd ', body, re.M):
            entries[init[1]] = body
    return entries


def bind_profiles(profiles, system, entries):
    for profile in profiles:
        available = []
        for variant in profile['variants']:
            name = variant['specialisation']
            target = system / 'specialisation' / name if name else system
            body = entries.get(str((target / 'init').resolve()))
            if body:
                available.append((variant['gpu'], body))
        if available:
            yield profile['id'], profile['title'], available


def menu(profiles):
    # NixOS has already loaded grubenv and consumed any one-time next_entry.
    yield 'export boot_once'
    yield 'export last_desktop'
    yield 'if [ -z "$boot_once" ]; then set default=boot-last; fi'
    yield f'set desktop={profiles[0][0]}'
    for desktop, _, choices in profiles:
        key = desktop.replace('-', '_')
        yield f'if [ "$last_desktop" = "{desktop}" ]; then set desktop={desktop}; fi'
        yield f'export last_gpu_{key}'
        yield f'set gpu_{key}={choices[0][0]}'
        for gpu, _ in choices:
            yield f'if [ "$last_gpu_{key}" = "{gpu}" ]; then set gpu_{key}={gpu}; fi'
        yield f'export gpu_{key}'

    # Exactly one root shortcut, even for missing or obsolete preferences.
    for desktop, title, choices in profiles:
        key = desktop.replace('-', '_')
        for gpu, body in choices:
            yield f'if [ "$desktop" = "{desktop}" -a "$gpu_{key}" = "{gpu}" ]; then'
            yield f'menuentry "Boot {title} ({gpu})" --id boot-last {{'
            yield body
            yield '}'
            yield 'fi'

    for desktop, title, choices in profiles:
        key = desktop.replace('-', '_')
        if len(choices) > 1:
            yield f'submenu "{title}" --id desktop-{desktop} {{'
            yield f'if [ -z "$boot_once" ]; then set default="gpu-$gpu_{key}"; fi'
        for gpu, body in choices:
            label, entry = (gpu, f'gpu-{gpu}') if len(choices) > 1 else (title, f'desktop-{desktop}')
            yield f'menuentry "{label}" --id {entry} {{'
            yield 'if [ -z "$boot_once" ]; then'
            yield f'  if [ "$last_desktop" != "{desktop}" -o "$last_gpu_{key}" != "{gpu}" ]; then'
            yield f'    set last_desktop={desktop}'
            yield f'    set last_gpu_{key}={gpu}'
            yield f'    if ! save_env last_desktop last_gpu_{key}; then echo "Cannot save boot preferences"; fi'
            yield '  fi'
            yield 'fi'
            yield body
            yield '}'
        if len(choices) > 1:
            yield '}'


def install(manifest, system, config, checker):
    original = config.read_text()
    before, begin, rest = original.partition('# BEGIN current boot profiles\n')
    current, end, after = rest.partition('# END current boot profiles\n')
    entries = current_entries(current)
    profiles = list(bind_profiles(json.loads(manifest.read_text()), system, entries))
    if not begin or not end or not profiles:
        sys.exit('Unrecognized current boot entries, leaving the native GRUB menu intact')

    # Never overwrite the native menu with a partial or invalid configuration.
    shortcuts = '\n'.join(menu(profiles))
    recovery = 'submenu "Native NixOS entries" --id native-nixos {\n' + current + '}\n'
    with tempfile.TemporaryDirectory(dir=config.parent) as tmp:
        candidate = Path(tmp) / 'grub.cfg'
        candidate.write_text(before + shortcuts + '\n' + recovery + after)
        subprocess.run([checker, candidate], check=True)
        candidate.replace(config)


if __name__ == '__main__':
    install(*map(Path, sys.argv[1:]))
