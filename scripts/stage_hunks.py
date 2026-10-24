#!/usr/bin/env python3
"""Filtra hunks de um `git diff` para preparar um commit de escopo fechado.

Uso:
  python3 scripts/stage_hunks.py <arquivo> <hunk-inicio> [<hunk-inicio> ...]

`hunk-inicio` é o número da linha ORIGINAL do cabeçalho `@@ -N,M +X,Y @@`.
O patch filtrado é aplicado ao índice com `git apply --cached` (o arquivo de
trabalho não é tocado).
"""
import subprocess
import sys


def main() -> int:
    path = sys.argv[1]
    keep = {int(value) for value in sys.argv[2:]}
    diff = subprocess.run(
        ['git', 'diff', 'HEAD', '--', path],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    if not diff.strip():
        print(f'ERRO: {path} não tem diff contra HEAD', file=sys.stderr)
        return 1

    lines = diff.splitlines(keepends=True)
    header: list[str] = []
    hunks: list[tuple[int, list[str]]] = []
    current: list[str] | None = None
    current_start = -1

    for line in lines:
        if line.startswith('@@'):
            if current is not None:
                hunks.append((current_start, current))
            current = [line]
            current_start = int(line.split()[1].split(',')[0].lstrip('-'))
        elif current is None:
            header.append(line)
        else:
            current.append(line)
    if current is not None:
        hunks.append((current_start, current))

    selected = [hunk for start, hunk in hunks if start in keep]
    missing = keep - {start for start, _ in hunks}
    if missing:
        print(f'ERRO: hunks não encontrados em {path}: {sorted(missing)}',
              file=sys.stderr)
        return 1

    patch = ''.join(header) + ''.join(line for hunk in selected for line in hunk)
    subprocess.run(
        ['git', 'apply', '--cached', '--unidiff-zero', '--whitespace=nowarn', '-'],
        input=patch,
        text=True,
        check=True,
    )
    print(f'{path}: {len(selected)} hunk(s) preparados no índice')
    return 0


if __name__ == '__main__':
    sys.exit(main())
