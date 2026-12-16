---
name: colab
description: Explain or operate the Google Colab CLI. Use for Colab CPU/GPU/TPU commands, SSH, session management, remote Python and shell jobs, training, file transfers, and saving Colab outputs or checkpoints to Hugging Face Hub (HF).
---

# Colab CLI and Hugging Face persistence

## Match the user's intent first

- **Command or explanation** (e.g. “给我一个 G4 命令行”, “colab cli 开一个 G4 的命令行给我”, “怎么连 SSH”). Return copyable commands for the user. Do not allocate, connect, retry, launch a terminal, stop sessions, or transfer anything. For syntax questions use local `colab version`, `colab skill` or `colab COMMAND --help` as needed.
- **Connect or inspect**. Use the existing session. Check `colab sessions` and `colab status -s NAME` when needed. If ambiguous, identify the target before acting. If missing, report it. Bare `colab ssh` can allocate a billable VM.
- **Create** (e.g. “帮我创建一个 G4 实例”). Make one allocation attempt for the requested hardware. Use a fresh, descriptive name with `-s` and check for collisions. This local CLI build supports `COLAB_CLI_ASSIGN_RETRIES=0` to disable its internal allocation retries. Check support after version changes. Keep the requested GPU, TPU and RAM choices.
- **Repeated allocation**. Retry only when requested (e.g. “帮我抢 G4，直到成功”). Use backoff, check server assignments after uncertain responses, and stop on success, cancellation, the user's limit, or a hard block such as missing entitlement. Resolve an ambiguous allocation before issuing another request.
- **Run a job**. Reuse a designated VM or create one within the requested scope. Track which VM this task created and whether the user wants it left running. Preserve existing sessions and machines created for handoff. Release a temporary job VM after verifying required outputs. Never use `stop --all` for routine cleanup.

## Choose the execution mode

Examples use `g4-shell` as a session name. Each example is independent. For a user asking for a **new G4 terminal**, give them this command to run locally with an unused name:

```bash
COLAB_CLI_ASSIGN_RETRIES=0 colab new -s g4-shell --gpu G4 && colab ssh -s g4-shell
```

For an **existing** session, give the human `colab ssh -s g4-shell`. Exiting this shell normally leaves a separately created VM running. `colab url -s g4-shell` returns a browser link to the session.

- **Agent shell commands** use `colab ssh -s NAME -- CMD` on an existing VM. The command runs in `/content` and returns its exit status. Pass external values as separate arguments. A single argument is interpreted as a remote shell line. Use `-- bash < script.sh` for a trusted local script.
- **Python** runs in the persistent Jupyter kernel via `colab exec`. Variables survive between calls. Use absolute paths under `/content` to share files with separate SSH processes. `colab restart-kernel -s NAME` clears Python state and interrupts active work while retaining VM files.
- **Interactive commands** belong in the user's terminal. Avoid agent-driven interactive SSH, REPL, Drive mount and VM authentication. Piped `colab repl` is supported. If SSH is unavailable or busy (429), use `colab exec` with `subprocess.run([...], check=True)` for reliable shell failure reporting. IPython `!cmd` can hide failures. `ssh --force` terminates existing SSH connections, including a user's terminal or IDE. Use only when explicitly authorized.

```bash
colab usage
colab ssh -s g4-shell -- nvidia-smi
colab ssh -s g4-shell -- tail -n 50 /content/train.log
colab install -s g4-shell transformers accelerate huggingface_hub
colab exec -s g4-shell --timeout 600 -f train.py
colab exec -s g4-shell <<'PY'
import subprocess
subprocess.run(["df", "-h", "/content"], check=True)
PY
colab upload -s g4-shell ./local_file /content/remote_file
colab download -s g4-shell /content/remote_file ./local_file
colab log -s g4-shell -n 20
```

## Long jobs and recovery

- `exec` and `run` default to **30 seconds without output** on this build. Increase `--timeout` for quiet phases or use `--timeout 0` to disable this CLI limit. Platform lifetimes still apply. Prefer a foreground kernel job with real progress output. Background execution is optional. When detaching, record the process ID, log path and final exit status.
- Monitor meaningful progress (steps, logs, GPU use, checkpoints). Idle limits vary. Avoid synthetic keepalive pings. Save checkpoints incrementally. After a timeout or disconnect, check the session, process and latest outputs before relaunching a job.
- `COLAB_CLI_ASSIGN_RETRIES=0 colab run -s trial --gpu T4 --timeout 0 script.py arg1` allocates a fresh VM and releases it even on script failure. Use for disposable work when automatic teardown is appropriate. Use a named session with `exec` or `run --keep` when recovery or post-run verification is needed. An SSH disconnect alone does not erase files. VM reclamation or `colab stop` can destroy them.
- **401/403**. Check CLI account and scopes locally with `colab whoami` and check `colab sessions`. `colab auth` supplies GCP credentials inside a VM. **404**. Recheck server assignments and the target name. Recreate only within the user's request.
- **502/503/504 or allocation timeout**. Check `colab sessions` before deciding whether the allocation failed. For a single attempt, report the outcome and stop. **400/412** can indicate unsupported hardware, entitlement, capacity or session limits. Keep the user's hardware choice.
- **[?]** marks a server assignment without a matching local record. Inspect `colab stop --help`. Builds supporting “Session name or endpoint” (including stable 0.8.1) accept `colab stop -s ENDPOINT` for a confirmed target. Older builds may require the web UI's Manage sessions. Only stop an identified, authorized VM.

## Persistence workflow — Colab to Hugging Face Hub

Use this workflow for authorized HF persistence. Keep files on the user's chosen storage when they specify another destination. Treat VM storage as temporary. Never print, echo, hardcode or log HF tokens, or pass their values in command arguments, notebook cells or `--env`.

### 1. Prepare a private repository locally

Check the account and target visibility. Set `repo` to the intended `owner/repository`. For an authorized new dataset repository:

```bash
hf auth whoami
hf repos create "$repo" --type dataset --private --exist-ok
```

For a model use `model` consistently. `--private` applies only at creation. Verify an existing repository's visibility before uploading private files.

### 2. Authenticate and push directly from the VM

Prefer a fine-grained write token scoped to the target repo. Use an existing approved VM secret or stream a scoped token file over non-interactive SSH to a short-lived Python process. Keep credentials outside output directories. Avoid overwriting the user's HF cache. If a temporary credential file is necessary, restrict permissions, delete only the task's copy in a `finally` block and check cleanup after failures or disconnects.

Example local `publish.py` for a completed dataset snapshot. Set `output` to the actual VM directory and list all intended files in `required` as relative paths. Choose a unique run path per snapshot and reuse it for retries of that snapshot.

```python
import sys
from pathlib import Path
from huggingface_hub import HfApi

repo_id, run_path = sys.argv[1:]
output = Path("/content/output")
required = ["metrics.json"]  # Include every required checkpoint and result.
for name in required:
    if not (output / name).is_file():
        raise FileNotFoundError(name)

token = sys.stdin.read().strip()
if not token:
    raise RuntimeError("Missing scoped HF credential")
api = HfApi(token=token)
if not api.repo_info(repo_id, repo_type="dataset").private:
    raise RuntimeError("Expected a private dataset repository")
commit = api.upload_folder(
    folder_path=output,
    path_in_repo=run_path,
    allow_patterns=required,
    repo_id=repo_id,
    repo_type="dataset",
    commit_message=f"Save {run_path} from Colab",
)
files = api.list_repo_files(repo_id, repo_type="dataset", revision=commit.oid)
missing = [name for name in required if f"{run_path}/{name}" not in files]
if missing:
    raise RuntimeError(f"Missing artifacts at {commit.oid}: {missing}")
print(commit.oid)
```

Set `run_path` to a path such as `runs/run_001` and `scoped_token_file` to the approved local file path. Upload the script to an unused path. Run the second command only after a successful upload.

```bash
colab upload -s g4-shell ./publish.py /content/publish.py
colab ssh -s g4-shell -- python /content/publish.py "$repo" "$run_path" < "$scoped_token_file"
```

For milestone uploads, use `HfApi.upload_file` or `upload_folder` on completed snapshots. With `transformers.Trainer`, use `push_to_hub=True`, `hub_model_id`, `hub_private_repo=True` and an appropriate checkpoint push strategy. Wait for asynchronous uploads to finish.

### 3. Verify before releasing the VM

Record the commit SHA as `revision`. Verify expected files at that revision, check sizes or hashes for critical checkpoints, and retrieve a small result locally when appropriate:

```bash
hf download "$repo" "$run_path/metrics.json" --repo-type dataset --revision "$revision" --local-dir ./results
```

On failure, preserve recoverable outputs, resolve the issue or report the blocker and running VM. After successful verification, release only the task's disposable session with `colab stop -s NAME`, then confirm via `colab sessions`. Report the saved location, revision and session state.
