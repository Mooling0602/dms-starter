"""Boot the generated menus in GRUB, replacing Linux payloads with serial probes."""

import os
import re
import select
import subprocess
import sys
import time
from pathlib import Path


menus, firmware = map(Path, sys.argv[1:])
env = Path('grubenv')
config = Path('grub.cfg')
qemu = [
    'qemu-system-x86_64', '-machine', 'q35,accel=kvm:tcg', '-m', '256',
    '-nodefaults', '-display', 'none', '-serial', 'stdio', '-nic', 'none',
    '-no-reboot', '-bios', firmware, '-drive', 'file=test.img,format=raw,if=virtio',
]

# Mirror the native NixOS one-time entry protocol before the generated section.
header = '''serial --unit=0 --speed=115200
terminal_input serial
terminal_output serial
if [ -s $prefix/grubenv ]; then load_env; fi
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


def read_env():
    run('mcopy', '-o', '-i', 'test.img', '::/grub/grubenv', env)
    return dict(line.split('=', 1) for line in run('grub-editenv', env, 'list').splitlines())


def probe(match):
    target = Path(match[1]).parent.name
    return f'  echo RESULT:{target}\n  halt\n'


def boot(mode, expected, *steps, timeout=0):
    print(f'GRUB {mode}: expect {expected}', flush=True)
    menu = (menus / f'{mode}.cfg').read_text()
    menu = re.sub(r'  search [^\n]+\n  linux \S+ init=(\S+) [^\n]+\n  initrd [^\n]+\n', probe, menu)
    assert '  linux ' not in menu
    menu = menu.replace('  echo old', '  echo RESULT:history\n  halt')
    if steps:
        timeout = -1
    config.write_text(header + menu.replace('set timeout=5', f'set timeout={timeout}'))
    run('grub-script-check', config)
    run('mcopy', '-o', '-i', 'test.img', config, '::/grub/')
    with subprocess.Popen(qemu, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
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
boot('both', 'dms-intel', (b'Native NixOS entries', b'v'), (b'*DankMaterialShell', b'\r'),
     (b'*NVIDIA', b'v'), (b'*Intel', b'\r'))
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
    assert not after.pop('next_entry', '') and after == saved
boot('both', 'system')
write_env('last_desktop=dms', 'last_gpu_dms=removed')
boot('both', 'dms-nvidia')
write_env('last_desktop=removed')
boot('both', 'system')  # Invalid desktop, valid Intel choice on the base.
env.write_bytes(b'corrupt' * 100)
write_env()
boot('both', 'noctalia-nvidia')
