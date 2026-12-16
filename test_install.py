"""Run with Python 3 and sh and/or pwsh on PATH. Uses isolated home directories."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parent
skill = (root / 'skills/colab/SKILL.md').read_bytes()
targets = ['.gemini/config/skills', '.claude/skills', '.agents/skills']


def test(command, script, flag):
    with tempfile.TemporaryDirectory(prefix='colab test ') as tmp:
        home = Path(tmp).resolve() / '测试 home'
        home.mkdir()
        env = dict(os.environ, HOME=str(home), USERPROFILE=str(home),
                   CODEX_HOME='', CLAUDE_CONFIG_DIR='')
        if script.parent.name == 'dist':
            script = Path(shutil.copy(script, tmp))

        def run(*args, code=0):
            result = subprocess.run([*command, str(script), *args], cwd=tmp, env=env,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            assert result.returncode == code, result.stdout

        files = [home / d / 'colab/SKILL.md' for d in targets]
        run(flag, code=1)
        assert not any(p.exists() for p in files)
        run()
        assert all(p.read_bytes() == skill for p in files)
        times = [p.stat().st_mtime_ns for p in files]
        run()
        run(flag)
        assert times == [p.stat().st_mtime_ns for p in files]
        files[0].write_bytes(b'local edit')
        files[1].unlink()
        run(code=1)
        assert files[0].read_bytes() == b'local edit' and files[1].read_bytes() == skill
        files[0].write_bytes(skill)
        legacy = home / '.codex/skills/colab'
        legacy.parent.mkdir(parents=True)
        files[2].parent.rename(legacy)
        run(flag)
        run()
        assert not files[2].exists() and (legacy / 'SKILL.md').read_bytes() == skill
        env['CLAUDE_CONFIG_DIR'] = str(home / 'custom claude')
        run()
        assert (home / 'custom claude/skills/colab/SKILL.md').read_bytes() == skill
        print('PASS', command, script.name)


if __name__ == '__main__':
    import sys
    subprocess.run([sys.executable, str(root / 'build.py')], check=True)
    count = 0
    for folder in (root, root / 'dist'):
        if os.name != 'nt':
            for shell in ('sh', 'dash', 'bash'):
                if shutil.which(shell):
                    test([shell], folder / 'install.sh', '--check')
                    count += 1
        for shell in ('pwsh', 'powershell.exe'):
            if shutil.which(shell) and (shell == 'pwsh' or os.name == 'nt'):
                test([shell, '-NoProfile', '-File'], folder / 'install.ps1', '-Check')
                count += 1
    if not count:
        sys.exit('No supported shell found.')
