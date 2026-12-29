# Rapport Semaine 2 — Projet 4 : Fonctions et procédures

**Module :** Langages formels et compilation — Licence Informatique  
**Objectif S2 :** Définition formelle $G = (N, T, P, S)$, grammaire BNF, priorités/conflits, 3 arbres syntaxiques, intégration Flex/Bison et 10 tests (`5` valides + `5` invalides)

---

## 1. Définition formelle de la grammaire $G = (N, T, P, S)$

La grammaire est formalisée dans [docs/grammaire.txt](file:///Users/user/mini-compilateur/docs/grammaire.txt) et implémentée dans [src/parser.y](file:///Users/user/mini-compilateur/src/parser.y).

- **Axiome ($S$) :** `programme`
- **Non-terminaux ($N$, 27 symboles) :** `programme`, `sous_programmes_opt`, `sous_programme`, `declaration_fonction`, `declaration_procedure`, `params_opt`, `liste_params`, `parametre`, `bloc_variables_opt`, `declarations`, `declaration`, `ident_liste`, `type_base`, `bloc_principal`, `instructions_opt`, `instruction`, `affectation`, `appel_procedure`, `appel_fonction`, `args_opt`, `liste_args`, `lecture`, `ecriture`, `retour`, `expr`, `terme`, `facteur`.
- **Terminaux ($T$, 27 tokens provenant de `src/lexer.l`) :** `ALGORITHME`, `VARIABLES`, `DEBUT`, `FIN`, `FONCTION`, `FINFONCTION`, `PROCEDURE`, `FINPROCEDURE`, `RETOURNER`, `LIRE`, `ECRIRE`, `ENTIER_KW`, `REEL_KW`, `AFFECTATION` (`<-`), `PAREN_OUVRANTE` (`(`), `PAREN_FERMANTE` (`)`), `VIRGULE` (`,`), `DEUX_POINTS` (`:`), `POINT_VIRGULE` (`;`), `PLUS` (`+`), `MOINS` (`-`), `MULT` (`*`), `DIV` (`/`), `ENTIER`, `REEL`, `IDENTIFIANT`, `CHAINE_LIT`.

---

## 2. Grammaire BNF complète ($P$)

```bnf
<programme> ::= ALGORITHME IDENTIFIANT <sous_programmes_opt> <bloc_variables_opt> <bloc_principal>

<sous_programmes_opt> ::= /* vide */ | <sous_programmes_opt> <sous_programme>
<sous_programme> ::= <declaration_fonction> | <declaration_procedure>

<declaration_fonction> ::= FONCTION IDENTIFIANT '(' <params_opt> ')' ':' <type_base>
                           <bloc_variables_opt> DEBUT <instructions_opt> FINFONCTION
<declaration_procedure> ::= PROCEDURE IDENTIFIANT '(' <params_opt> ')'
                            <bloc_variables_opt> DEBUT <instructions_opt> FINPROCEDURE

<params_opt> ::= /* vide */ | <liste_params>
<liste_params> ::= <parametre> | <liste_params> ',' <parametre>
<parametre> ::= IDENTIFIANT ':' <type_base> | IDENTIFIANT

<bloc_variables_opt> ::= /* vide */ | VARIABLES <declarations>
<declarations> ::= <declaration> | <declarations> <declaration>
<declaration> ::= <ident_liste> ':' <type_base> ';'
<ident_liste> ::= IDENTIFIANT | <ident_liste> ',' IDENTIFIANT
<type_base> ::= ENTIER_KW | REEL_KW

<bloc_principal> ::= DEBUT <instructions_opt> FIN
<instructions_opt> ::= /* vide */ | <instructions_opt> <instruction>
<instruction> ::= <affectation> ';' | <appel_procedure> ';' | <lecture> ';' | <ecriture> ';' | <retour> ';'

<affectation> ::= IDENTIFIANT '<-' <expr>
<appel_procedure> ::= IDENTIFIANT '(' <args_opt> ')'
<appel_fonction> ::= IDENTIFIANT '(' <args_opt> ')'
<args_opt> ::= /* vide */ | <liste_args>
<liste_args> ::= <expr> | <liste_args> ',' <expr>

<lecture> ::= LIRE '(' IDENTIFIANT ')'
<ecriture> ::= ECRIRE '(' <expr> ')' | ECRIRE '(' CHAINE_LIT ')'
<retour> ::= RETOURNER <expr>

<expr> ::= <expr> '+' <expr> | <expr> '-' <expr> | <expr> '*' <expr> | <expr> '/' <expr>
         | '-' <expr> | '(' <expr> ')' | <terme>
<terme> ::= <facteur>
<facteur> ::= ENTIER | REEL | <appel_fonction> | IDENTIFIANT
```

---

## 3. Priorités des opérateurs et analyse des conflits

### 3.1 Priorités et associativités (Bison)

Déclarées par ordre croissant de priorité dans [src/parser.y](file:///Users/user/mini-compilateur/src/parser.y#L74-L76) :
1. `%left PLUS MOINS` : `+` et `-` binaires, associatifs à gauche.
2. `%left MULT DIV` : `*` et `/` prioritaires sur `+` et `-`, associatifs à gauche.
3. `%right UMOINS` : `-` unaire (`MOINS expr %prec UMOINS`), prioritaire sur les opérateurs binaires.

### 3.2 Vérification des conflits (`bison -v`)

L'exécution de `bison -v -d src/parser.y` donne :
- **Conflits `shift/reduce` : `0`**
- **Conflits `reduce/reduce` : `0`**

Absence de conflit grâce à :
- La séparation contextuelle entre `affectation` (`IDENTIFIANT <- ...`) et `appel_procedure` (`IDENTIFIANT (...)`), distingués avec 1 token de lookahead (`AFFECTATION` vs `PAREN_OUVRANTE`).
- La séparation entre `appel_procedure` (instruction suivie de `;`) et `appel_fonction` (dans `facteur` d'une expression).
- Les déclarations de précédence `%left` / `%right` sur `expr`.
- **Note sur `parametre` :** la seconde production `IDENTIFIANT` (sans `: type_base`) est distinguée avec 1 lookahead (`,` ou `)`) et émet un diagnostic explicite (`Parametre '...' sans type interdit`, code de sortie `1`).

---

## 4. Trois arbres syntaxiques

Les trois arbres syntaxiques ci-dessous suivent exactement les dérivations de `src/parser.y` :

1. **Expression avec priorité et parenthèses :** `(a + b) / 2`  
   `expr` → `expr` (`( expr + expr )`) `/` `expr(2)`
2. **Affectation avec appel de fonction :** `resultat <- Moyenne(12, 16);`  
   `instruction` → `affectation` (`resultat <- expr(appel_fonction(Moyenne(12, 16)))`) `;`
3. **Déclaration de fonction :** `Fonction Double(x : Entier) : Entier Debut Retourner x * 2; FinFonction`

*(Les versions dessinées en haute résolution sont intégrées dans [docs/rapport_semaine2.docx](file:///Users/user/mini-compilateur/docs/rapport_semaine2.docx).)*

---

## 5. Intégration Flex / Bison et compilation

Dans le [Makefile](file:///Users/user/mini-compilateur/Makefile) :
1. `bison -d -o build/parser.tab.c src/parser.y` génère l'analyseur syntaxique et les codes de tokens (`build/parser.tab.h`).
2. `flex -o build/lex.yy.c src/lexer.l` inclut `symbol_table.h` et `parser.tab.h` pour partager les tokens et `YYSTYPE`.
3. `gcc -Wall -Wextra -g -Isrc -Ibuild build/parser.tab.c build/lex.yy.c src/symbol_table.c -o compilateur` produit l'exécutable `compilateur`.

---

## 6. Jeux de tests S2 (5 valides et 5 invalides)

| Fichier | Catégorie | Cas testé | Résultat observé | Code |
|---|---|---|---|---|
| `tests/semaine2/valides/gestion_notes.algo` | Valide | Exemple Projet 4 (`Fonction Moyenne`, `Procedure Afficher`) | `ALGORITHME VALIDE` | `0` |
| `tests/semaine2/valides/test1.algo` | Valide | Fonctions, procédures, `Lire`, `Ecrire`, variables | `ALGORITHME VALIDE` | `0` |
| `tests/semaine2/valides/expressions_commentaires.algo` | Valide | Priorités, `-` unaire, réels, commentaires | `ALGORITHME VALIDE` | `0` |
| `tests/semaine2/valides/procedures_sans_params.algo` | Valide | Sous-programmes sans paramètres, sans bloc `Variables` | `ALGORITHME VALIDE` | `0` |
| `tests/semaine2/valides/appels_imbriques.algo` | Valide | Appels imbriqués `carre(somme2(2, 3)) + (-1)` | `ALGORITHME VALIDE` | `0` |
| `tests/semaine2/invalides/syn_point_virgule_manquant.algo` | Invalide syntaxe | `;` manquant après `x <- 12 + 5` | `Analyse syntaxique : ECHEC` (ligne 8) | `1` |
| `tests/semaine2/invalides/syn_parenthese_manquante.algo` | Invalide syntaxe | `)` manquante dans `(a + b / 2;` | `Analyse syntaxique : ECHEC` (ligne 10) | `1` |
| `tests/semaine2/invalides/syn_finfonction_manquant.algo` | Invalide syntaxe | `Fin` au lieu de `FinFonction` | `Analyse syntaxique : ECHEC` (ligne 6) | `1` |
| `tests/semaine2/invalides/syn_debut_manquant.algo` | Invalide syntaxe | Mot-clé `Debut` manquant avant instruction | `Analyse syntaxique : ECHEC` (ligne 6) | `1` |
| `tests/semaine2/invalides/syn_param_sans_type.algo` | Invalide (Projet 4) | Paramètre sans type `Fonction f(a) : Entier` | `Parametre 'a' sans type interdit` (ligne 3) | `1` |

### Démonstrations vérifiées dans le terminal

```text
$ ./compilateur < tests/semaine2/valides/gestion_notes.algo
Analyse lexicale : OK
Analyse syntaxique : OK
Analyse semantique : OK
ALGORITHME VALIDE

$ ./compilateur < tests/semaine2/invalides/syn_point_virgule_manquant.algo
Ligne 8 | Syntaxique | syntax error
Analyse lexicale : OK
Analyse syntaxique : ECHEC
ALGORITHME INVALIDE

$ ./compilateur < tests/semaine2/invalides/syn_param_sans_type.algo
Ligne 3 | Semantique | Parametre 'a' sans type interdit
Analyse lexicale : OK
Analyse syntaxique : OK
Analyse semantique : ECHEC
ALGORITHME INVALIDE
```
