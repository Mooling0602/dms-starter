"""Boot the generated menus in GRUB, replacing Linux payloads with serial probes."""

import os
import re
import select
import subprocess
import sys
import time
from pathlib import Path


menus, firmware, native = map(Path, sys.argv[1:])
env = Path('grubenv')
config = Path('grub.cfg')
qemu = [
    'qemu-system-x86_64', '-machine', 'q35,accel=kvm:tcg', '-m', '256',
    '-nodefaults', '-display', 'none', '-serial', 'stdio', '-nic', 'none',
    '-no-reboot', '-bios', firmware,
]

serial = '''serial --unit=0 --speed=115200
terminal_input serial
terminal_output serial
'''
# Mirror the NixOS preamble only in the synthetic menu tests.
header = '''if [ -s $prefix/grubenv ]; then load_env; fi
if [ "$next_entry" ]; then
  set default="$next_entry"
  set next_entry=
  save_env next_entry
  set boot_once=true
else
  set default=0
fi
'''


def run(*args):
    return subprocess.check_output(args, text=True)


def write_env(*values):
    if values:
        run('grub-editenv', env, 'set', *values)
    run('mcopy', '-o', '-i', 'test.img', env, '::/grub/')


def disk_env():
    run('mcopy', '-o', '-i', 'test.img', '::/grub/grubenv', env)
    return env.read_bytes()


def read_env():
    disk_env()
    values = dict(line.split('=', 1) for line in run('grub-editenv', env, 'list').splitlines())
    # NixOS consumes next_entry by saving an empty value, not deleting it.
    if values.get('next_entry') == '':
        del values['next_entry']
    return values


def probe(match):
    target = Path(match[1]).parent.name
    return f'  echo RESULT:{target}\n  halt\n'


def native_probe(match):
    # Keep upstream's UUID search. Verify every referenced marker file on FAT.
    kernel, init, target, initrds = match.groups()
    assert Path(init).parent.name == target and Path(init).name == 'init'
    checks = ' -a '.join(f'-s {path}' for path in [kernel, *initrds.split()])
    return f'  if [ {checks} ]; then echo RESULT:{target}; else echo RESULT:missing; fi\n  halt\n'


def boot(mode, expected, *steps, timeout=0, readonly=False):
    print(f'GRUB {mode}: expect {expected}', flush=True)
    if isinstance(mode, int):
        menu = (native / f'g{mode}.cfg').read_text()
        # The serial test does not ship graphics modules, fonts or a splash.
        preamble, graphics = menu.split('    # Setup the graphics stack', 1)
        start = re.search(r'^(?:export boot_once|if \[ -z "\$boot_once")', graphics, re.M)
        menu = preamble + graphics[start.start():]
        menu = re.sub(r'  linux (\S+) init=(\S+) quiet test=(\S+)\n  initrd ([^\n]+)\n', native_probe, menu)
    else:
        menu = header + (menus / f'{mode}.cfg').read_text()
        menu = re.sub(r'  search [^\n]+\n  linux \S+ init=(\S+) [^\n]+\n  initrd [^\n]+\n', probe, menu)
        menu = menu.replace('  echo old', '  echo RESULT:history\n  halt')
    assert '  linux ' not in menu and '  initrd ' not in menu
    if steps:
        timeout = -1
    config.write_text(serial + menu.replace('set timeout=5', f'set timeout={timeout}'))
    run('grub-script-check', config)
    run('mcopy', '-o', '-i', 'test.img', config, '::/grub/')
    drive = 'file=test.img,format=raw,if=virtio' + (',readonly=on' if readonly else '')
    with subprocess.Popen([*qemu, '-drive', drive], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT) as vm:
        log = b''
        cursor = 0
        deadline = time.monotonic() + 45
        try:
            while time.monotonic() < deadline:
                # Wait until GRUB finishes drawing, not just the first line of
                # the new screen. The serial driver can discard earlier input.
                if select.select([vm.stdout], [], [], 0.25)[0]:
                    chunk = os.read(vm.stdout.fileno(), 4096)
                    if not chunk:
                        break
                    log += chunk
                elif steps and steps[0][0] in log[cursor:]:
                    (_, keys), *steps = steps
                    cursor = len(log)
                    deadline = time.monotonic() + 12
                    vm.stdin.write(keys)
                    vm.stdin.flush()
            assert vm.wait(timeout=2) == 0 and not steps, log[-1500:]
            assert re.findall(rb'RESULT:([\w-]+)', log) == [expected.encode()], log[-1500:]
            return log
        except subprocess.TimeoutExpired:
            raise AssertionError((steps, log[-1500:])) from None
        finally:
            if vm.poll() is None:
                vm.kill()


boot('both', 'noctalia-nvidia')  # Missing environment block.
run('grub-editenv', env, 'create')
write_env('last_desktop=removed', 'last_gpu_noctalia=removed', 'last_gpu_dms=NVIDIA')
boot('both', 'noctalia-nvidia')
assert read_env()['last_desktop'] == 'noctalia'

# GRUB's text menu accepts v for down and ^ for up. Select DMS, then Intel.
select_dms_intel = [(b'Native NixOS entries', b'v'), (b'*DankMaterialShell', b'\r'),
                    (b'*NVIDIA', b'v'), (b'*Intel', b'\r')]
boot('both', 'dms-intel', *select_dms_intel)
saved = dict(last_desktop='dms', last_gpu_noctalia='NVIDIA', last_gpu_dms='Intel')
assert read_env() == saved
boot('both', 'dms-intel', timeout=5)
boot('gpus', 'system', (b'Native NixOS entries', b'v'), (b'*Intel', b'\r'))
saved['last_gpu_noctalia'] = 'Intel'
assert read_env() == saved
boot('gpus', 'system')
boot('both', 'dms-intel')
boot('mixed', 'dms')
boot('desktops', 'system', (b'Native NixOS entries', b'^'), (b'*Noctalia', b'\r'))
saved['last_desktop'] = 'noctalia'
assert read_env() == saved
boot('both', 'system')

for mode, path, expected in [
    ('both', 'desktop-dms>gpu-NVIDIA', 'dms-nvidia'),
    ('gpus', 'gpu-NVIDIA', 'noctalia-nvidia'),
    ('desktops', 'desktop-dms', 'dms'),
    ('both', 'native-nixos>0', 'dms-intel'),
    ('both', 'History>0', 'history'),
]:
    write_env(f'next_entry={path}')
    boot(mode, expected, timeout=1)
    after = read_env()
    assert after == saved, (after, saved)
boot('both', 'system')
write_env('last_desktop=dms', 'last_gpu_dms=removed')
boot('both', 'dms-nvidia')
write_env('last_desktop=removed')
boot('both', 'system')  # Invalid desktop, valid Intel choice on the base.

# Use the actual NixOS preamble and menus. DMS Intel moves from a child to
# the base, disappears for one generation, then returns as a child.
write_env('last_desktop=dms', 'last_gpu_dms=Intel', 'last_gpu_noctalia=NVIDIA')
saved = read_env()
for generation, target in [(1, 'dms-intel'), (2, 'dms-intel'), (3, 'noctalia-nvidia'), (4, 'dms-intel')]:
    boot(generation, f'g{generation}-{target}')
    assert read_env() == saved
for path, target in [('NixOS - All configurations>2>0', 'g2-dms-intel'),
                     ('native-nixos>0', 'g4-noctalia-intel'),
                     ('desktop-noctalia>gpu-Intel', 'g4-noctalia-intel')]:
    write_env(f'next_entry={path}')
    boot(4, target)
    after = read_env()
    assert after == saved, (after, saved)
boot(4, 'g4-dms-intel')

# A read-only disk cannot consume next_entry. Confirm the upstream limitation
# and check that a subsequent writable boot consumes it without changing preferences.
write_env('next_entry=desktop-noctalia>gpu-Intel')
boot(4, 'g4-noctalia-intel', readonly=True)
assert read_env() == {**saved, 'next_entry': 'desktop-noctalia>gpu-Intel'}
boot(4, 'g4-noctalia-intel')
assert read_env() == saved
boot(4, 'g4-dms-intel')

# Each failure must still reach the selected payload without changing disk state.
run('grub-editenv', env, 'create')
write_env('last_desktop=removed')
before = env.read_bytes()
log = boot(4, 'g4-dms-intel', *select_dms_intel, readonly=True)
assert b'Cannot save boot preferences' in log, log[-1000:]
assert disk_env() == before
space = len(before.split(b'last_desktop=removed\n', 1)[1])
write_env('pad=' + 'x' * (space - len(b'pad=\n') - 1))
before = env.read_bytes()
log = boot(4, 'g4-dms-intel', *select_dms_intel)
assert b'Cannot save boot preferences' in log and b'environment block too small' in log, log[-1000:]
assert disk_env() == before
env.write_bytes(b'corrupt' * 100)
write_env()
log = boot(4, 'g4-noctalia-nvidia')
assert b'invalid environment block' in log and disk_env() == b'corrupt' * 100
