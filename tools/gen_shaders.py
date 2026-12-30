#!/usr/bin/env python3
"""Runs upstream's gen_android_spirv.py with its shaders compiled in parallel.

Usage: gen_shaders.py <gen_android_spirv.py> <jobs> <shader_dir>...

Upstream's script compiles one shader at a time, each in its own process with its own files. Here those processes go
to a pool. The script then runs unchanged with --strict, which compiles whatever is missing and fails on any error.
"""

import importlib.util
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor


def main():
    script, jobs, dirs = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
    spec = importlib.util.spec_from_file_location("gen_android_spirv", script)
    gen = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(gen)

    run = subprocess.run
    compiles = []
    with ThreadPoolExecutor(jobs) as pool:

        def run_in_pool(cmd, **kwargs):
            compiles.append((cmd, pool.submit(run, cmd, **kwargs)))
            return subprocess.CompletedProcess(cmd, 0, "", "")

        subprocess.run = run_in_pool
        sys.argv = [script, *dirs]
        gen.main()
        subprocess.run = run

    failed = False
    for cmd, future in compiles:
        result = future.result()
        if result.returncode:
            failed = True
            print(f"{os.path.basename(cmd[2])}: {result.stderr.strip()}", file=sys.stderr)
    if failed:
        return 1
    return run([sys.executable, script, "--strict", *dirs]).returncode


if __name__ == "__main__":
    sys.exit(main())
