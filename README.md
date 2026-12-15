# Nano PDB — Modelo Físico em PostgreSQL

Implementação do modelo físico em **PostgreSQL** do **Nano PDB**, um banco de dados relacional de escopo reduzido inspirado no *Protein Data Bank* (PDB), desenvolvido como trabalho final da disciplina de **Banco de Dados I** (UFPA).

O banco armazena estruturas tridimensionais de proteínas e complexos proteicos determinados experimentalmente, organizando **métodos experimentais**, **entradas PDB**, **componentes proteicos**, **cadeias**, **resíduos de aminoácidos**, **modelos estruturais** e **posições atômicas** (coordenadas `X, Y, Z`).

## Estrutura do Repositório

```text
NanoPDB/
├── README.md                  # Documentação e instruções de execução
├── docker-compose.yml         # Instância local do PostgreSQL 16 com inicialização automática
├── .env.example               # Exemplo de variáveis de ambiente
├── .gitignore                 # Arquivos ignorados pelo Git
├── docs/                      # Artefatos do trabalho (artigo, especificação, DER e DBML)
├── sql/                       # Scripts SQL em ordem de execução
│   ├── 01_schema.sql          # DDL das 7 tabelas, PKs, FKs, UNIQUEs e CHECKs
│   ├── 02_indexes.sql         # Os 8 índices definidos no modelo físico
│   ├── 03_triggers.sql        # Trigger para garantir a Regra de Negócio 4
│   ├── 04_seed.sql            # Dados de exemplo (1CRN, 4HHB e 1D3Z)
│   └── 05_queries.sql         # Consultas de demonstração e validação
├── scripts/                   # Utilitários em Python
│   └── view_pymol.py          # Reconstrói .pdb a partir do banco e abre no PyMOL
└── tests/                     # Validação automatizada de restrições
    └── test_constraints.sql   # 17 testes (UNIQUE, CHECK, RESTRICT/CASCADE e Regra 4)
```

## Modelo de Dados

- **7 tabelas**: `metodo_experimental`, `entrada`, `componente_proteico`, `cadeia_proteica`, `residuo_de_aminoacido`, `modelo_estrutural` e `posicao_atomica`.
- **8 índices**: 7 índices em chaves estrangeiras + índice composto `idx_posicao_elemento_atomo (elemento, nome_atomo)`.
- **Regra de Negócio 4**: garantida por trigger (`trg_validar_mesma_entrada_posicao_atomica`), impedindo que uma posição atômica associe um resíduo e um modelo estrutural pertencentes a entradas PDB diferentes.

## Pré-requisitos

- Docker e Docker Compose (ou Podman Compose).

## Como Executar

### 1. (Opcional) Configurar variáveis de ambiente

O `docker-compose.yml` já possui valores padrão (`nanopdb`, `nanopdb_user`, `nanopdb_pass`, porta `5433`). Se quiser personalizá-los:

```bash
cp .env.example .env
```

### 2. Subir o banco de dados

Na primeira inicialização, os scripts `01_schema.sql` a `04_seed.sql` são executados automaticamente na ordem:

```bash
docker compose up -d
```

### 3. Executar as consultas de exemplo

```bash
docker compose exec -T db psql -U nanopdb_user -d nanopdb < sql/05_queries.sql
```

### 4. Executar a bateria de testes de integridade

Todos os 17 testes rodam dentro de uma transação com `ROLLBACK` ao final, sem alterar os dados do banco:

```bash
docker compose exec -T db psql -U nanopdb_user -d nanopdb -v ON_ERROR_STOP=1 < tests/test_constraints.sql
```

### 5. Acessar o console interativo (`psql`)

```bash
docker compose exec db psql -U nanopdb_user -d nanopdb
```

### 6. Zerar e recriar o banco do zero

```bash
docker compose down -v && docker compose up -d
```

## Visualização 3D com PyMOL

O script [scripts/view_pymol.py](scripts/view_pymol.py) consulta as coordenadas no PostgreSQL, reconstrói o formato padrão `.pdb` (incluindo múltiplos modelos `MODEL`/`ENDMDL` e conformações alternativas) e abre a proteína no **PyMOL**.

### Instalação do PyMOL (escolha uma opção)

```bash
# Fedora
sudo dnf install pymol python3-qt5

# ou via Conda (conda-forge)
conda install -c conda-forge pymol-open-source
```

*(Opcional)* Instale o driver PostgreSQL para conexão direta sem usar `docker compose exec`:

```bash
pip install -r requirements.txt
```

### Exemplos de uso

```bash
# Listar entradas disponíveis no banco
python3 scripts/view_pymol.py --list

# Abrir uma proteína diretamente no PyMOL
python3 scripts/view_pymol.py 1CRN

# Abrir apenas um modelo específico (ex.: RMN 1D3Z)
python3 scripts/view_pymol.py 1D3Z --modelo 1

# Exportar o arquivo .pdb sem abrir o PyMOL
python3 scripts/view_pymol.py 4HHB --export-only

# Renderizar imagem PNG em modo headless
python3 scripts/view_pymol.py 1CRN --png exports/1CRN.png
```
