"""Build standalone, offline installers from the tracked skill and scripts."""
from base64 import b64encode
from pathlib import Path

root = Path(__file__).resolve().parent
out = root / 'dist'
out.mkdir(exist_ok=True)
skill = (root / 'skills/colab/SKILL.md').read_bytes()
marker = 'END_OF_COLAB_SKILL'
if (not skill.endswith(b'\n') or skill.endswith(b'\n\n') or
        b'\0' in skill or marker.encode() in skill.splitlines()):
    raise ValueError('Expected a text skill with one final newline and no delimiter collision')


def bundle(name, prefix, line):
    lines = (root / name).read_text(encoding='utf-8').splitlines()
    index, = (i for i, s in enumerate(lines) if s.startswith(prefix))
    lines[index] = line
    path = out / name
    path.write_bytes(('\n'.join(lines) + '\n').encode('utf-8'))
    return path


bundle('install.sh', '    cat "', f"    cat <<'{marker}'\n{skill.decode('utf-8')}{marker}").chmod(0o755)
bundle('install.ps1', '$payload = ', "$payload = [Convert]::FromBase64String('" + b64encode(skill).decode('ascii') + "')")
