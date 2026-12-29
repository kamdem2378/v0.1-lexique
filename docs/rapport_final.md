# Rapport Final — Mini-Compilateur (Projet 4 : Fonctions et procédures)

**Module :** Langages formels et compilation — Licence Informatique  
**Outils :** Flex, GNU Bison, C, GCC, Make, Git / GitHub  
**Dépôt :** `mini-compilateur/` (`v1.0-final`)

---

## 1. Contexte, objectifs et architecture générale

Ce projet consiste à concevoir et réaliser un mini-compilateur de vérification statique pour des algorithmes écrits en pseudo-code, centré sur le **Projet 4 : Fonctions et procédures**. Le vérificateur analyse un fichier `.algo` fourni sur l'entrée standard (`stdin`), valide successivement le lexique, la syntaxe et la sémantique, puis produit un verdict (`ALGORITHME VALIDE` avec code de sortie `0`, ou `ALGORITHME INVALIDE` avec code `1`) accompagné des diagnostics détaillés (`Ligne X | Categorie | Cause`).

### 1.1 Exigences fonctionnelles (F01 à F08)

- **F01–F02 (Lexique) :** reconnaissance des mots-clés, identifiants, constantes, opérateurs, chaînes, commentaires et signalement des caractères interdits avec comptage exact des lignes.
- **F03–F04 (Syntaxe) :** validation de la structure `Algorithme / sous-programmes / Variables / Debut / Fin`, application des productions BNF et des priorités d'opérateurs.
- **F05–F06 (Sémantique) :** construction d'une table des symboles avec gestion des portées et signatures ; détection des doubles déclarations, identifiants/appels non déclarés, incompatibilités de types et règles propres aux fonctions/procédures.
- **F07–F08 (Livrables) :** verdict fiable, diagnostics explicites, tests reproductibles (`make test`) et documentation complète.

### 1.2 Architecture et organisation du dépôt

```text
mini-compilateur/
├── src/
│   ├── lexer.l          # Analyseur lexical Flex (+ mode démo S1)
│   ├── parser.y         # Grammaire Bison et contrôles sémantiques
│   ├── symbol_table.h   # Interface C de la table des symboles
│   └── symbol_table.c   # Liste chaînée, portées et signatures
├── tests/
│   ├── semaine1/        # 5 tests lexicaux (3 valides, 2 invalides)
│   ├── semaine2/        # 10 tests syntaxiques (5 valides, 5 invalides)
│   └── semaine3/        # 15 tests complets (5 valides, 3 lex., 3 synt., 4 sém.)
├── docs/
│   ├── grammaire.txt
│   ├── rapport_semaine1.md / .docx
│   ├── rapport_semaine2.md / .docx
│   └── rapport_final.md / .docx
├── Makefile
└── README.md
```

---

## 2. Phase 1 — Analyse lexicale (`src/lexer.l`)

- **Alphabet $\Sigma$ :** lettres `[a-zA-Z]`, souligné `_`, chiffres `[0-9]`, opérateurs/séparateurs `{+, -, *, /, <, (, ), ,, :, ;}`, délimiteurs `"`, `//`, `/*`, `*/`, blancs `[ \t\r\n]`.
- **Mots-clés (13) :** `Algorithme`, `Variables`, `Debut`, `Fin`, `Fonction`, `FinFonction`, `Procedure`, `FinProcedure`, `Retourner`, `Lire`, `Ecrire`, `Entier`, `Reel`.
- **Unités paramétrées :**
  - `ENTIER` : `[0-9]+`
  - `REEL` : `[0-9]+\.[0-9]+`
  - `IDENTIFIANT` : `[a-zA-Z_][a-zA-Z0-9_]*`
  - `CHAINE_LIT` : analysée via l'état exclusif `%x CHAINE` (détection de chaîne non fermée avant `\n` ou `<<EOF>>`).
- **Commentaires :** `//.*` et état exclusif `%x COMMENTAIRE_MULTI` (comptage des `\n` et erreur sur `/*` non fermé en fin de fichier).
- **Mode démonstration :** activé via `flex -DMODE_LEXER_DEMO`, cible `make demo-lex` → `./build/lex_demo`.

---

## 3. Phase 2 — Grammaire BNF et analyse syntaxique (`src/parser.y`)

- **Définition formelle :** $G = (N, T, P, S)$ avec axiome $S = \text{programme}$, 27 non-terminaux et 27 terminaux (voir [docs/grammaire.txt](file:///Users/user/mini-compilateur/docs/grammaire.txt)).
- **Priorités et associativités :** `%left PLUS MOINS < %left MULT DIV < %right UMOINS`.
- **Analyse des conflits (`bison -v`) :** **0 conflit `shift/reduce`** et **0 conflit `reduce/reduce`**. La séparation entre `affectation` (`IDENTIFIANT <- ...`) et `appel_procedure` (`IDENTIFIANT (...)`) se décide avec 1 token de lookahead (`AFFECTATION` vs `PAREN_OUVRANTE`), et `appel_fonction` est isolé dans `facteur`.

---

## 4. Phase 3 — Table des symboles et contrôles sémantiques

### 4.1 Structure de la table des symboles ([src/symbol_table.h](file:///Users/user/mini-compilateur/src/symbol_table.h), [src/symbol_table.c](file:///Users/user/mini-compilateur/src/symbol_table.c))

Chaque symbole stocke : `nom`, `nature` (`SYM_VARIABLE`, `SYM_PARAMETRE`, `SYM_FONCTION`, `SYM_PROCEDURE`), `type` (`TYPE_ENTIER`, `TYPE_REEL`, `TYPE_VOID`, `TYPE_INCONNU`), `portee` (`0` globale, `1` locale), `nb_params` et `params_types`.

- `entrer_portee()` incrémente la portée à l'entrée d'une `Fonction` ou `Procedure`.
- `rechercher_symbole()` cherche de la portée interne (`1`) vers la portée globale (`0`), permettant le masquage d'une variable globale par un paramètre ou une variable locale homonyme.
- `sortir_portee()` retire les symboles locaux des recherches actives (isolant ainsi chaque sous-programme) tout en les conservant dans `archive_locaux` pour l'affichage final complet par portée (`afficher_table()`).

### 4.2 Contrôles sémantiques implémentés

1. **Double déclaration** dans une même portée (globale ou locale).
2. **Typage complet des variables** (`declaration` propage `type_base` à tous les identifiants de `ident_liste`).
3. **Utilisation avant déclaration** (`affectation`, `Lire`, `facteur`).
4. **Compatibilité des types à l'affectation** : `Entier ← Entier`, `Reel ← Reel`, conversion implicite `Reel ← Entier` autorisée, `Entier ← Reel` interdite.
5. **Paramètre sans type** dans une fonction/procédure rejeté (`Parametre '...' sans type interdit`).
6. **Existence du sous-programme** lors d'un appel.
7. **Nombre exact d'arguments** lors d'un appel (ex. `Moyenne(12)` → `2 parametre(s) attendu(s), 1 recu(s)`).
8. **Compatibilité de type de chaque argument** (`Entier → Reel` autorisée, `Reel → Entier` rejetée).
9. **Règles sur `Retourner` :** interdit hors sous-programme, interdit dans une `Procedure`, type compatible obligatoire dans une `Fonction`, et présence d'au moins un `Retourner` vérifiée dans toute `Fonction`.
10. **Usages incohérents de nature :** appel d'une `Procedure` dans une expression, affectation ou `Lire` sur un sous-programme, ou nom de sous-programme utilisé sans parenthèses.

---

## 5. Compilation, suite de tests (15 tests S3) et résultats

Commandes de compilation et de test reproductibles via [Makefile](file:///Users/user/mini-compilateur/Makefile) :

```bash
make clean
make
make demo-lex
make test
```

Tous les tests des trois semaines ont été exécutés avec succès (`make test` : **S1: 5**, **S2: 10**, **S3: 15**) :

- **5 tests valides (`tests/semaine3/valides/`, `EXIT=0`) :** `gestion_notes.algo`, `test1.algo`, `expressions_commentaires.algo`, `procedures_sans_params.algo`, `appels_imbriques.algo`.
- **3 tests lexicaux invalides (`EXIT=1`) :** `lex_caractere_interdit.algo` (`@`), `lex_chaine_non_fermee.algo`, `lex_commentaire_non_ferme.algo`.
- **3 tests syntaxiques invalides (`EXIT=1`) :** `syn_point_virgule_manquant.algo`, `syn_parenthese_manquante.algo`, `syn_finfonction_manquant.algo`.
- **4 tests sémantiques invalides (`EXIT=1`) :** `sem_moyenne_nb_args.algo`, `sem_appel_inconnu.algo`, `sem_retour_procedure_et_type.algo`, `sem_affectation_et_arg_incompatibles.algo`.

*(Les détails complets, schémas d'architecture, automates, arbres syntaxiques et captures de sorties réelles figurent dans le document Word de 10 pages [docs/rapport_final.docx](file:///Users/user/mini-compilateur/docs/rapport_final.docx).)*
