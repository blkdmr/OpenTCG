#!/usr/bin/env python3
"""Exercise the real GD-Sync adapter using separate Godot processes."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile
import time

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--godot", default="godot")
parser.add_argument("--cloud", action="store_true", help="Use configured cloud keys instead of the SDK's local transport.")
parser.add_argument("--scenario", choices=["match", "surrender", "disconnect", "late"])
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]

with tempfile.TemporaryDirectory(prefix="opentcg-gdsync-") as temporary:
    folder = Path(temporary)
    for scenario in [args.scenario] if args.scenario else ["match", "surrender", "disconnect", "late"]:
        room = folder / scenario
        processes = []
        logs = []

        def launch(role):
            path = folder / f"{scenario}-{role}.log"
            log = path.open("w", encoding="utf-8")
            logs.append((path, log))
            command = [args.godot, "--headless", "--path", str(root), "--script", str(root / "tests/test_gdsync.gd"), "--", role, str(room), scenario]
            if args.cloud:
                command.append("--cloud")
            process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
            processes.append(process)
            return process

        def wait_file(path):
            deadline = time.monotonic() + 55
            while not path.exists():
                if time.monotonic() >= deadline or any(process.poll() is not None for process in processes):
                    raise RuntimeError(f"Timed out waiting for {path.name}")
                time.sleep(0.05)

        try:
            launch("host")
            wait_file(room)
            launch("join")
            if scenario == "late":
                wait_file(Path(str(room) + ".started"))
                probe = launch("late")
                if probe.wait(timeout=60) != 0:
                    raise RuntimeError("Late-admission probe failed")
                Path(str(room) + ".late_done").touch()
            deadline = time.monotonic() + 70
            while any(process.poll() is None for process in processes):
                if any(process.poll() not in [None, 0] for process in processes):
                    raise RuntimeError("A Godot peer failed")
                if time.monotonic() >= deadline:
                    raise RuntimeError("Godot peers did not finish")
                time.sleep(0.05)
            if any(process.returncode != 0 for process in processes):
                raise RuntimeError("A Godot peer failed")
            for path, log in logs:
                log.flush()
                output = path.read_text(encoding="utf-8")
                if any(marker in output for marker in ["SCRIPT ERROR", "ERROR:", "Parse Error"]) or "0 failures" not in output:
                    raise RuntimeError(f"Errors or missing completion marker in {path.name}")
            results = [json.loads(Path(str(room) + f".{role}.result").read_text(encoding="utf-8")) for role in ["host", "join"]]
            if scenario != "disconnect" and (results[0]["winner"] != results[1]["winner"] or results[0]["revision"] != results[1]["revision"]):
                raise RuntimeError("Peers disagree on the final result/revision")
            if any(result["received_messages"] == 0 for result in results):
                raise RuntimeError("A peer received no application messages")
            print(f"GD-SYNC {scenario}: passed; received application bytes {sum(result['application_bytes'] for result in results)}", flush=True)
        except (RuntimeError, subprocess.TimeoutExpired):
            for path, log in logs:
                log.flush()
                print(f"--- {path.name} ---\n{path.read_text(encoding='utf-8')}")
            raise
        finally:
            for process in processes:
                if process.poll() is None:
                    process.terminate()
                    process.wait(timeout=5)
            for _, log in logs:
                log.close()
