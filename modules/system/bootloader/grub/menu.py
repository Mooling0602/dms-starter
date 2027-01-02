"""Add desktop shortcuts to a freshly installed NixOS GRUB menu."""

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path


class MenuError(ValueError):
    """The manifest and native current generation cannot be paired safely."""


def current_entries(section):
    # Match only native Linux entries. Never infer a target from a translated
    # title, entry index or generation number. Keep the entire command body.
    entries = {}
    preamble, *blocks = re.split(r'^menuentry ', section, flags=re.M)
    if preamble.strip():
        raise MenuError('Unexpected text before the current generation')
    for block in blocks:
        match = re.fullmatch(r'[^\n]+ \{\n(.*?\n)\}\s*', block, re.S)
        if not match or re.search(r'^\}$', match[1], re.M):
            raise MenuError('Unexpected native menu entry format')
        body = match[1]
        commands = [line.split() for line in body.splitlines() if line.strip()]
        boot = [cmd for cmd in commands if cmd[0] in ('linux', 'initrd')]
        if [cmd[0] for cmd in boot] != ['linux', 'initrd'] or len(boot[1]) < 2:
            raise MenuError('Expected one Linux command and one initrd command per entry')
        init = [arg[5:] for arg in boot[0][2:] if arg.startswith('init=')]
        if len(init) != 1 or not init[0] or init[0] in entries:
            raise MenuError('Missing or ambiguous native init path')
        entries[init[0]] = body
    return entries


def bind_profiles(profiles, system, entries):
    remaining = entries.copy()
    base_count = 0
    bound = []
    for profile in profiles:
        choices = []
        for variant in profile['variants']:
            name = variant['specialisation']
            if name is None:
                base_count += 1
                target = system
            else:
                target = system / 'specialisation' / name
            init = str((target / 'init').resolve(strict=True))
            if init not in remaining:
                raise MenuError(f'Missing or reused native entry for {init}')
            choices.append((variant['gpu'], remaining.pop(init)))
        if not choices:
            raise MenuError('Empty desktop profile')
        bound.append((profile['id'], profile['title'], choices))
    if base_count != 1 or remaining:
        raise MenuError('Expected the base system and every direct specialisation exactly once')
    return bound


def default_entry(variable, prefix, values):
    # GRUB passes the remainder of a one-time path into the submenu itself.
    # Never substitute an unchecked environment value into a menu ID.
    yield 'if [ -z "$boot_once" ]; then'
    yield f'  set default={prefix}-{values[0]}'
    for value in values[1:]:
        yield f'  if [ "${variable}" = "{value}" ]; then set default={prefix}-{value}; fi'
    yield 'fi'


def remember(preferences):
    if not preferences:
        return
    changed = ' -o '.join(f'"${k}" != "{v}"' for k, v in preferences.items())
    yield 'if [ -z "$boot_once" -a -s "$prefix/grubenv" ]; then'
    yield f'  if [ {changed} ]; then'
    for name, value in preferences.items():
        yield f'    set {name}={value}'
    yield f'    if ! save_env {" ".join(preferences)}; then echo "Cannot save boot preferences"; fi'
    yield '  fi'
    yield 'fi'


def menu(profiles):
    # On timeout GRUB follows the selected submenu with its timeout set to 0.
    # Manual navigation still highlights that desktop's own GPU preference.
    desktops = len(profiles) > 1
    if desktops:
        yield 'export boot_once'
        yield 'export last_desktop'
        yield from default_entry('last_desktop', 'desktop', [p[0] for p in profiles])
    for desktop, title, choices in profiles:
        gpus = len(choices) > 1
        gpu_key = 'last_gpu_' + desktop.replace('-', '_')
        if desktops and gpus:
            yield f'export {gpu_key}'
            yield f'submenu "{title}" --id desktop-{desktop} {{'
        if gpus:
            yield from default_entry(gpu_key, 'gpu', [gpu for gpu, _ in choices])
        for gpu, body in choices:
            label, entry = (gpu, f'gpu-{gpu}') if gpus else (title, f'desktop-{desktop}')
            yield f'menuentry "{label}" --id {entry} {{'
            preferences = {}
            if desktops:
                preferences['last_desktop'] = desktop
            if gpus:
                preferences[gpu_key] = gpu
            yield from remember(preferences)
            yield body
            yield '}'
        if desktops and gpus:
            yield '}'


def install(manifest, system, config, checker):
    original = config.read_text()
    # The native graphics setup can leave indentation before extraConfig.
    parts = re.split(r'^[ \t]*# (BEGIN|END) current boot profiles\n', original, flags=re.M)
    if len(parts) != 5 or parts[1::2] != ['BEGIN', 'END']:
        raise MenuError('Expected a single marked current generation')
    before, current, after = parts[::2]
    entries = current_entries(current)
    profiles = bind_profiles(json.loads(manifest.read_text()), system, entries)

    # Never overwrite the native menu with a partial or invalid configuration.
    shortcuts = '\n'.join(menu(profiles))
    recovery = 'submenu "Native NixOS entries" --id native-nixos {\n' + current + '}\n'
    with tempfile.TemporaryDirectory(dir=config.parent) as tmp:
        candidate = Path(tmp) / 'grub.cfg'
        candidate.write_text(before + shortcuts + '\n' + recovery + after)
        subprocess.run([checker, candidate], check=True)
        candidate.replace(config)


if __name__ == '__main__':
    try:
        install(*map(Path, sys.argv[1:]))
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f'Cannot generate boot shortcuts, leaving the native GRUB menu intact: {error}')
