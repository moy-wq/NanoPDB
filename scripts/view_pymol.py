#!/usr/bin/env python3
"""
Visualizador de estruturas do Nano PDB utilizando PyMOL.

Consulta as coordenadas atômicas diretamente no PostgreSQL do Nano PDB,
reconstrói o arquivo no formato padrão PDB (.pdb) e abre a estrutura no PyMOL
(via API Python do PyMOL ou executável `pymol` do sistema).

Exemplos de uso:
    python3 scripts/view_pymol.py --list
    python3 scripts/view_pymol.py 1CRN
    python3 scripts/view_pymol.py 1D3Z --modelo 1
    python3 scripts/view_pymol.py 4HHB --export-only --output exports/4HHB.pdb
    python3 scripts/view_pymol.py 1CRN --png exports/1CRN.png
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

# Mapeamento IUPAC de código de aminoácido de 1 letra para 3 letras (padrão PDB)
AA_1_TO_3: dict[str, str] = {
    "A": "ALA",
    "R": "ARG",
    "N": "ASN",
    "D": "ASP",
    "C": "CYS",
    "Q": "GLN",
    "E": "GLU",
    "G": "GLY",
    "H": "HIS",
    "I": "ILE",
    "L": "LEU",
    "K": "LYS",
    "M": "MET",
    "F": "PHE",
    "P": "PRO",
    "S": "SER",
    "T": "THR",
    "W": "TRP",
    "Y": "TYR",
    "V": "VAL",
    "U": "SEC",
    "O": "PYL",
    "B": "ASX",
    "Z": "GLX",
    "X": "UNK",
}

PROJECT_ROOT = Path(__file__).resolve().parent.parent


def load_env_file(env_path: Path) -> dict[str, str]:
    """Lê variáveis simples KEY=VALUE do arquivo .env, se existir."""
    values: dict[str, str] = {}
    if not env_path.is_file():
        return values
    for raw_line in env_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, val = line.split("=", 1)
        values[key.strip()] = val.strip().strip('"').strip("'")
    return values


def get_db_config() -> dict[str, Any]:
    """Retorna parâmetros de conexão usando variáveis de ambiente, .env ou padrões."""
    dotenv = load_env_file(PROJECT_ROOT / ".env")

    def env(key: str, default: str) -> str:
        return os.environ.get(key) or dotenv.get(key) or default

    return {
        "host": env("POSTGRES_HOST", "localhost"),
        "port": int(env("POSTGRES_PORT", "5433")),
        "dbname": env("POSTGRES_DB", "nanopdb"),
        "user": env("POSTGRES_USER", "nanopdb_user"),
        "password": env("POSTGRES_PASSWORD", "nanopdb_pass"),
    }


def query_db(sql: str, params: tuple[Any, ...] = ()) -> list[tuple[Any, ...]]:
    """
    Executa consulta no PostgreSQL usando psycopg (v3), psycopg2 ou fallback via
    `docker compose exec -T db psql`.
    """
    cfg = get_db_config()

    # 1. Tenta psycopg (v3)
    try:
        import psycopg  # type: ignore

        with psycopg.connect(**cfg) as conn:
            with conn.cursor() as cur:
                cur.execute(sql, params)
                return cur.fetchall()
    except ImportError:
        pass

    # 2. Tenta psycopg2
    try:
        import psycopg2  # type: ignore

        with psycopg2.connect(**cfg) as conn:
            with conn.cursor() as cur:
                cur.execute(sql, params)
                return cur.fetchall()
    except ImportError:
        pass

    # 3. Fallback sem driver Python: usa psql dentro do container Docker
    return query_via_docker_psql(sql, params, cfg)


def _sql_literal(value: Any) -> str:
    if value is None:
        return "NULL"
    if isinstance(value, (int, float)):
        return str(value)
    escaped = str(value).replace("'", "''")
    return f"'{escaped}'"


def query_via_docker_psql(
    sql: str, params: tuple[Any, ...], cfg: dict[str, Any]
) -> list[tuple[Any, ...]]:
    """Fallback que executa a consulta no container `db` via `docker compose exec`."""
    rendered = sql
    for param in params:
        rendered = rendered.replace("%s", _sql_literal(param), 1)

    cmd = [
        "docker",
        "compose",
        "exec",
        "-T",
        "db",
        "psql",
        "-U",
        str(cfg["user"]),
        "-d",
        str(cfg["dbname"]),
        "-t",
        "-A",
        "-F",
        "\t",
        "-c",
        rendered,
    ]
    result = subprocess.run(
        cmd,
        cwd=PROJECT_ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        raise RuntimeError(
            "Não foi possível conectar ao PostgreSQL (nem via psycopg/psycopg2, nem via docker compose).\n"
            f"Detalhes: {result.stderr.strip()}"
        )

    rows: list[tuple[Any, ...]] = []
    for line in result.stdout.splitlines():
        if not line.strip():
            continue
        rows.append(tuple(line.split("\t")))
    return rows


def list_entries() -> None:
    """Lista todas as entradas disponíveis no Nano PDB."""
    sql = """
        SELECT
            e.codigo,
            m.nome,
            COALESCE(e.resolucao::text, 'N/A'),
            COUNT(DISTINCT me.id),
            COUNT(DISTINCT pa.id)
        FROM entrada e
        JOIN metodo_experimental m ON m.id = e.id_metodo
        LEFT JOIN modelo_estrutural me ON me.id_entrada = e.id
        LEFT JOIN posicao_atomica pa ON pa.id_modelo_estrutural = me.id
        GROUP BY e.id, e.codigo, m.nome, e.resolucao
        ORDER BY e.codigo;
    """
    rows = query_db(sql)
    if not rows:
        print("Nenhuma entrada encontrada no banco Nano PDB.")
        return

    print(f"{'CÓDIGO':<10} {'MODELOS':<8} {'ÁTOMOS':<8} {'RES.(Å)':<10} MÉTODO")
    print("-" * 70)
    for codigo, metodo, resolucao, modelos, atomos in rows:
        print(f"{codigo:<10} {str(modelos):<8} {str(atomos):<8} {str(resolucao):<10} {metodo}")


def format_atom_name(nome_atomo: str, elemento: str) -> str:
    """Formata o nome do átomo em 4 caracteres seguindo a convenção PDB."""
    atom = nome_atomo.strip()
    if len(atom) >= 4:
        return atom[:4]
    if len(elemento.strip()) == 2:
        return f"{atom:<4}"
    return f" {atom:<3}"


def build_pdb_string(codigo: str, numero_modelo: int | None = None) -> tuple[str, int]:
    """
    Consulta uma entrada no Nano PDB e retorna (conteudo_pdb, total_atomos).
    """
    meta_sql = """
        SELECT e.codigo, e.titulo, e.data_liberacao, m.nome
        FROM entrada e
        JOIN metodo_experimental m ON m.id = e.id_metodo
        WHERE UPPER(e.codigo) = UPPER(%s);
    """
    meta_rows = query_db(meta_sql, (codigo,))
    if not meta_rows:
        raise ValueError(f"Entrada '{codigo}' não encontrada no Nano PDB.")

    pdb_code, titulo, data_lib, metodo = meta_rows[0]

    atoms_sql = """
        SELECT
            me.numero_modelo,
            pa.id_registro,
            pa.nome_atomo,
            COALESCE(pa.cod_alt_pos, ''),
            COALESCE(SUBSTRING(cp.sequencia FROM r.pos_sequencia FOR 1), 'X') AS aa_1,
            COALESCE(NULLIF(c.cod_cadeia_autor, ''), c.cod_cadeia) AS cadeia,
            r.pos_sequencia,
            pa.coordenada_x,
            pa.coordenada_y,
            pa.coordenada_z,
            pa.elemento
        FROM entrada e
        JOIN modelo_estrutural me
          ON me.id_entrada = e.id
        JOIN posicao_atomica pa
          ON pa.id_modelo_estrutural = me.id
        JOIN residuo_de_aminoacido r
          ON r.id = pa.id_residuo
        JOIN cadeia_proteica c
          ON c.id = r.id_cadeia
        JOIN componente_proteico cp
          ON cp.id = c.id_componente_proteico
        WHERE UPPER(e.codigo) = UPPER(%s)
          AND (%s IS NULL OR me.numero_modelo = %s)
        ORDER BY me.numero_modelo, pa.id_registro;
    """
    if numero_modelo is None:
        atoms_sql = atoms_sql.replace("AND (%s IS NULL OR me.numero_modelo = %s)", "")
        atom_rows = query_db(atoms_sql, (codigo,))
    else:
        atom_rows = query_db(atoms_sql, (codigo, numero_modelo, numero_modelo))

    if not atom_rows:
        raise ValueError(
            f"Nenhum átomo encontrado para a entrada '{pdb_code}'"
            + (f" (modelo {numero_modelo})" if numero_modelo is not None else "")
            + "."
        )

    lines: list[str] = [
        f"HEADER    {'PROTEIN':<40}{str(data_lib):<11} {str(pdb_code):<4}",
        f"TITLE     {str(titulo)[:70]}",
        f"EXPDTA    {str(metodo)[:70]}",
    ]

    # Agrupa linhas por número de modelo
    models: dict[int, list[tuple[Any, ...]]] = {}
    for row in atom_rows:
        m_num = int(row[0])
        models.setdefault(m_num, []).append(row)

    use_model_blocks = len(models) > 1
    for m_num, rows in models.items():
        if use_model_blocks:
            lines.append(f"MODEL     {m_num:>4}")
        for (
            _model,
            id_reg,
            nome_atomo,
            cod_alt,
            aa_1,
            cadeia,
            pos_seq,
            x,
            y,
            z,
            elemento,
        ) in rows:
            atom_fmt = format_atom_name(str(nome_atomo), str(elemento))
            alt_loc = (str(cod_alt).strip() or " ")[0]
            res_name = AA_1_TO_3.get(str(aa_1).upper(), "UNK")
            chain_id = (str(cadeia).strip() or "A")[0]
            elem_fmt = str(elemento).strip().upper()[:2]

            atom_line = (
                f"ATOM  "
                f"{int(id_reg):>5d} "
                f"{atom_fmt}"
                f"{alt_loc}"
                f"{res_name:>3} "
                f"{chain_id}"
                f"{int(pos_seq):>4d}    "
                f"{float(x):>8.3f}"
                f"{float(y):>8.3f}"
                f"{float(z):>8.3f}"
                f"{1.00:>6.2f}"
                f"{0.00:>6.2f}          "
                f"{elem_fmt:>2}"
            )
            lines.append(atom_line)
        if use_model_blocks:
            lines.append("ENDMDL")

    lines.append("END")
    return "\n".join(lines) + "\n", len(atom_rows)


def apply_pymol_style_commands(obj_name: str, atom_count: int) -> list[str]:
    """Retorna comandos de estilização do PyMOL adequados ao tamanho da estrutura."""
    commands = [
        "bg_color white",
        f"hide everything, {obj_name}",
    ]
    if atom_count >= 50:
        commands.extend(
            [
                f"show cartoon, {obj_name}",
                f"util.cbc {obj_name}",
            ]
        )
    else:
        # Para estruturas reduzidas (ex.: seed de exemplo), mostra sticks + esferas
        commands.extend(
            [
                f"show sticks, {obj_name}",
                f"show spheres, {obj_name}",
                f"set sphere_scale, 0.25, {obj_name}",
                f"util.cbaw {obj_name}",
                f"label {obj_name}, name",
            ]
        )
    commands.extend(
        [
            f"zoom {obj_name}, 2",
            "set all_states, on",
        ]
    )
    return commands


def open_in_pymol(
    pdb_content: str,
    obj_name: str,
    atom_count: int,
    output_pdb: Path | None = None,
    png_path: Path | None = None,
) -> None:
    """Abre a estrutura no PyMOL via executável `pymol` (preferencial) ou API Python."""
    style_cmds = apply_pymol_style_commands(obj_name, atom_count)

    # Em modo gráfico (sem --png), verifica se o binding Qt está disponível
    if png_path is None:
        try:
            import pymol  # type: ignore  # noqa: F401
        except ImportError:
            pass
        else:
            try:
                import pymol.Qt  # type: ignore  # noqa: F401
            except ImportError as exc:
                raise RuntimeError(
                    "O PyMOL está instalado, mas falta a interface gráfica Qt (PyQt5/PyQt6).\n"
                    "No Fedora, instale com:\n"
                    "  sudo dnf install python3-qt5\n"
                    "  (ou: sudo dnf install python3-pyqt6)\n"
                    "Ou renderize sem janela gráfica usando:\n"
                    f"  python3 scripts/view_pymol.py {obj_name} --png exports/{obj_name}.png"
                ) from exc

    # 1. Prefere o executável `pymol` (roda Qt na thread principal corretamente)
    pymol_bin = shutil.which("pymol")
    if pymol_bin:
        tmp_dir = Path(tempfile.mkdtemp(prefix="nanopdb_pymol_"))
        pdb_file = output_pdb if output_pdb else tmp_dir / f"{obj_name}.pdb"
        pdb_file.parent.mkdir(parents=True, exist_ok=True)
        pdb_file.write_text(pdb_content, encoding="utf-8")

        pml_lines = [f"load {pdb_file.resolve()}, {obj_name}", *style_cmds]
        if png_path:
            png_path.parent.mkdir(parents=True, exist_ok=True)
            pml_lines.extend(
                [
                    "ray 1024, 768",
                    f"png {png_path.resolve()}, dpi=150",
                    "quit",
                ]
            )

        pml_file = tmp_dir / f"{obj_name}.pml"
        pml_file.write_text("\n".join(pml_lines) + "\n", encoding="utf-8")

        args = [pymol_bin, "-cq", str(pml_file)] if png_path else [pymol_bin, str(pml_file)]
        subprocess.run(args, check=True)
        if png_path:
            print(f"Imagem renderizada com sucesso em: {png_path}")
        return

    # 2. Fallback: API Python do PyMOL (ex.: ambientes Conda sem binário no PATH)
    try:
        import pymol  # type: ignore
        from pymol import cmd  # type: ignore

        launch_args = ["pymol", "-cq"] if png_path else ["pymol"]
        pymol.finish_launching(launch_args)

        cmd.read_pdbstr(pdb_content, obj_name)
        for line in style_cmds:
            cmd.do(line)

        if png_path:
            png_path.parent.mkdir(parents=True, exist_ok=True)
            cmd.ray(1024, 768)
            cmd.png(str(png_path), dpi=150)
            cmd.quit()
            print(f"Imagem renderizada com sucesso em: {png_path}")
        else:
            print(f"Estrutura '{obj_name}' aberta no PyMOL ({atom_count} átomos).")
        return
    except ImportError:
        pass

    raise RuntimeError(
        "PyMOL não encontrado neste ambiente.\n"
        "Instale uma das opções abaixo e tente novamente:\n"
        "  • Fedora: sudo dnf install pymol python3-qt5\n"
        "  • Conda:  conda install -c conda-forge pymol-open-source\n"
        "  • Ou exporte apenas o .pdb com: --export-only --output exports/estrutura.pdb"
    )


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Visualiza proteínas armazenadas no Nano PDB usando PyMOL."
    )
    parser.add_argument(
        "codigo",
        nargs="?",
        help="Código PDB da entrada no banco (ex.: 1CRN, 4HHB, 1D3Z).",
    )
    parser.add_argument(
        "--list",
        action="store_true",
        help="Lista todas as entradas cadastradas no Nano PDB.",
    )
    parser.add_argument(
        "--modelo",
        type=int,
        default=None,
        help="Número de um modelo estrutural específico (padrão: todos os modelos).",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=None,
        help="Salva o arquivo .pdb reconstruído neste caminho.",
    )
    parser.add_argument(
        "--export-only",
        action="store_true",
        help="Apenas exporta o arquivo .pdb sem abrir o PyMOL.",
    )
    parser.add_argument(
        "--png",
        type=Path,
        default=None,
        help="Renderiza a estrutura em PNG (modo headless) sem abrir a janela do PyMOL.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()

    try:
        if args.list:
            list_entries()
            return 0

        if not args.codigo:
            print("Informe o código PDB (ex.: 1CRN) ou use --list.", file=sys.stderr)
            return 2

        pdb_content, atom_count = build_pdb_string(args.codigo, args.modelo)
        obj_name = args.codigo.upper()

        output_pdb = args.output
        if args.export_only and output_pdb is None:
            output_pdb = PROJECT_ROOT / "exports" / f"{obj_name}.pdb"

        if output_pdb is not None:
            output_pdb.parent.mkdir(parents=True, exist_ok=True)
            output_pdb.write_text(pdb_content, encoding="utf-8")
            print(f"Arquivo PDB salvo em: {output_pdb} ({atom_count} átomos).")

        if not args.export_only:
            open_in_pymol(
                pdb_content=pdb_content,
                obj_name=obj_name,
                atom_count=atom_count,
                output_pdb=output_pdb,
                png_path=args.png,
            )
        return 0
    except Exception as exc:
        print(f"Erro: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
