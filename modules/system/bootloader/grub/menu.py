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


def menu(profiles):
    # NixOS has already loaded grubenv and consumed any one-time next_entry.
    yield 'export boot_once'
    yield 'export last_desktop'
    yield 'if [ -z "$boot_once" ]; then set default=boot-last; fi'
    yield f'set desktop={profiles[0][0]}'
    for desktop, _, choices in profiles:
        key = desktop.replace('-', '_')
        yield f'if [ "$last_desktop" = "{desktop}" ]; then set desktop={desktop}; fi'
        if len(choices) == 1:
            continue
        yield f'export last_gpu_{key}'
        yield f'set gpu_{key}={choices[0][0]}'
        for gpu, _ in choices:
            yield f'if [ "$last_gpu_{key}" = "{gpu}" ]; then set gpu_{key}={gpu}; fi'
        yield f'export gpu_{key}'

    # Exactly one root shortcut, even for missing or obsolete preferences.
    for desktop, title, choices in profiles:
        key = desktop.replace('-', '_')
        for gpu, body in choices:
            condition = f'"$desktop" = "{desktop}"'
            if len(choices) > 1:
                condition += f' -a "$gpu_{key}" = "{gpu}"'
            label = f'{title} ({gpu})' if len(choices) > 1 else title
            yield f'if [ {condition} ]; then'
            yield f'menuentry "Boot {label}" --id boot-last {{'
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
            preferences = {'last_desktop': desktop}
            if len(choices) > 1:
                preferences[f'last_gpu_{key}'] = gpu
            changed = ' -o '.join(f'"${k}" != "{v}"' for k, v in preferences.items())
            yield f'  if [ {changed} ]; then'
            for name, value in preferences.items():
                yield f'    set {name}={value}'
            yield f'    if ! save_env {" ".join(preferences)}; then echo "Cannot save boot preferences"; fi'
            yield '  fi'
            yield 'fi'
            yield body
            yield '}'
        if len(choices) > 1:
            yield '}'


def install(manifest, system, config, checker):
    original = config.read_text()
    parts = re.split(r'^# (BEGIN|END) current boot profiles\n', original, flags=re.M)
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
