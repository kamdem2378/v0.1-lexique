# Mini-Compilateur — Projet 4 : Fonctions et procédures

Vérificateur lexical, syntaxique et sémantique d'algorithmes écrits en pseudo-code (Licence Informatique — Langages formels et compilation).

## Prérequis

- `flex`
- `bison`
- `gcc` (ou `clang`)
- `make`

Sur Ubuntu / WSL2 :

```bash
sudo apt update
sudo apt install flex bison gcc make git
```

## Organisation du dépôt

```text
mini-compilateur/
├── src/
│   ├── lexer.l          # Analyseur lexical (Flex) + mode démo S1
│   ├── parser.y         # Analyseur syntaxique et contrôles sémantiques (Bison)
│   ├── symbol_table.c   # Gestion des symboles, portées et signatures
│   └── symbol_table.h   # Déclarations C de la table des symboles
├── tests/
│   ├── semaine1/        # 5 tests lexicaux (3 valides, 2 invalides)
│   │   ├── valides/
│   │   └── invalides/
│   ├── semaine2/        # 10 tests syntaxiques (5 valides, 5 invalides)
│   │   ├── valides/
│   │   └── invalides/
│   └── semaine3/        # 15 tests complets (5 valides, 3 lex., 3 synt., 4 sém.)
│       ├── valides/
│       └── invalides/
├── docs/
│   ├── grammaire.txt
│   ├── rapport_semaine1.md / rapport_semaine1.docx
│   ├── rapport_semaine2.md / rapport_semaine2.docx
│   └── rapport_final.md / rapport_final.docx
├── Makefile
└── README.md
```

## Compilation et exécution

### Semaine 1 : Démonstration de l'analyseur lexical seul

```bash
make demo-lex
./build/lex_demo < tests/semaine1/valides/gestion_notes.algo
./build/lex_demo < tests/semaine1/invalides/lex_caractere_interdit.algo
```

Ou manuellement sans `make` :

```bash
mkdir -p build
flex -DMODE_LEXER_DEMO -o build/lex_demo.c src/lexer.l
gcc -Wall -Wextra -g build/lex_demo.c -o build/lex_demo
```

### Semaine 2 & Semaine 3 : Compilateur complet (Flex + Bison + Table des symboles)

```bash
make
./compilateur < tests/semaine2/valides/gestion_notes.algo
./compilateur < tests/semaine2/invalides/syn_point_virgule_manquant.algo
./compilateur < tests/semaine3/invalides/sem_moyenne_nb_args.algo
```

Ou manuellement sans `make` :

```bash
mkdir -p build
bison -d -o build/parser.tab.c src/parser.y
flex -o build/lex.yy.c src/lexer.l
gcc -Wall -Wextra -g -Isrc -Ibuild build/parser.tab.c build/lex.yy.c src/symbol_table.c -o compilateur
```

### Exécution automatisée de toute la suite de tests (S1 + S2 + S3)

```bash
make test
```

### Nettoyage

```bash
make clean
```
