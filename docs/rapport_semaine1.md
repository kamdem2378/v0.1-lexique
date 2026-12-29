# Rapport Semaine 1 — Projet 4 : Fonctions et procédures

**Module :** Langages formels et compilation — Licence Informatique  
**Objectif S1 :** Définition du langage, expressions régulières, automates finis et analyseur lexical (`src/lexer.l`)

---

## 1. Contexte et portée du Projet 4

Le **Projet 4** porte sur la vérification d'algorithmes structurés avec des **fonctions** et des **procédures**, des paramètres typés par valeur, des variables locales/globales, des appels et l'instruction `Retourner` (autorisée uniquement dans les fonctions).

En Semaine 1, le travail porte sur la phase d'**analyse lexicale** : définir l'alphabet, les mots-clés, les tokens, les expressions régulières et les automates finis, puis livrer un analyseur lexical autonome capable d'afficher chaque token avec son numéro de ligne et de rejeter tout lexème invalide.

---

## 2. Alphabet du langage

L'alphabet $\Sigma$ reconnu par le langage se compose des classes de caractères suivantes :

- **Lettres :** $L = \{a\text{–}z, A\text{–}Z\}$
- **Chiffres :** $D = \{0\text{–}9\}$
- **Souligné :** $\{\_\}$ (autorisé dans les identifiants)
- **Opérateurs et séparateurs :** $\{+, -, *, /, <, (, ), ,, :, ;\}$ (avec `<` utilisé uniquement dans `<-`)
- **Délimiteurs spéciaux :** `"` (chaînes littérales), `//`, `/*`, `*/` (commentaires)
- **Séparateurs blancs :** espace, tabulation `\t`, retour chariot `\r`, saut de ligne `\n`

Tout caractère hors de ce cadre (ex. `@`, `#`, `$`, etc.) en dehors d'une chaîne ou d'un commentaire déclenche une erreur lexicale signalant la ligne et le caractère interdit.

---

## 3. Mots-clés, tokens et expressions régulières

### 3.1 Mots-clés du langage

| Mot-clé | Token généré | Rôle |
|---|---|---|
| `Algorithme` | `ALGORITHME` | En-tête du programme |
| `Variables` | `VARIABLES` | Début du bloc de déclarations |
| `Debut` | `DEBUT` | Début du corps d'un bloc / sous-programme |
| `Fin` | `FIN` | Fin du programme principal |
| `Fonction` | `FONCTION` | Déclaration d'une fonction |
| `FinFonction` | `FINFONCTION` | Fin d'une fonction |
| `Procedure` | `PROCEDURE` | Déclaration d'une procédure |
| `FinProcedure` | `FINPROCEDURE` | Fin d'une procédure |
| `Retourner` | `RETOURNER` | Valeur retournée par une fonction |
| `Lire` | `LIRE` | Lecture d'une variable |
| `Ecrire` | `ECRIRE` | Affichage d'une expression ou chaîne |
| `Entier` | `ENTIER_KW` | Type entier |
| `Reel` | `REEL_KW` | Type réel |

### 3.2 Opérateurs, séparateurs et unités lexicales paramétrées

| Catégorie | Token | Expression régulière | Exemples |
|---|---|---|---|
| Affectation | `AFFECTATION` | `<-` | `<-` |
| Parenthèse ouvrante | `PAREN_OUVRANTE` | `\(` | `(` |
| Parenthèse fermante | `PAREN_FERMANTE` | `\)` | `)` |
| Virgule | `VIRGULE` | `,` | `,` |
| Deux-points | `DEUX_POINTS` | `:` | `:` |
| Point-virgule | `POINT_VIRGULE` | `;` | `;` |
| Addition | `PLUS` | `\+` | `+` |
| Soustraction / moins | `MOINS` | `-` | `-` |
| Multiplication | `MULT` | `\*` | `*` |
| Division | `DIV` | `/` | `/` |
| Constante réelle | `REEL` | `[0-9]+\.[0-9]+` | `2.5`, `4.0` |
| Constante entière | `ENTIER` | `[0-9]+` | `12`, `16` |
| Identifiant | `IDENTIFIANT` | `[a-zA-Z_][a-zA-Z0-9_]*` | `Moyenne`, `note1` |
| Chaîne littérale | `CHAINE_LIT` | `"([^"\n\\]\|\\.)*"` | `"Resultat :"` |

Les espaces (`[ \t\r]+`), les commentaires ligne (`"//".*`) et les commentaires multi-lignes (`/* ... */`) sont ignorés ; `\n` incrémente le compteur de lignes `yylineno_local`.

---

## 4. Automates finis déterministes (AFD)

### Automate 1 — Identifiants (`IDENTIFIANT`)

Expression régulière : `[a-zA-Z_][a-zA-Z0-9_]*` (en Flex, les mots-clés sont placés avant la règle `{ID}` et ont priorité lors d'une correspondance de même longueur).

- États : $Q = \{q_0, q_1\}$, état initial $q_0$, état acceptant $F = \{q_1\}$.

```mermaid
stateDiagram-v2
    [*] --> q0
    q0 --> q1 : "[a-zA-Z_]"
    q1 --> q1 : "[a-zA-Z0-9_]"
    q1 --> [*] : "autre (accepte IDENTIFIANT ou mot-cle)"
```

### Automate 2 — Constantes numériques (`ENTIER` et `REEL`)

Expressions régulières : `[0-9]+` pour `ENTIER` et `[0-9]+\.[0-9]+` pour `REEL`.

- États : $Q = \{q_0, q_1, q_2, q_3\}$, état initial $q_0$, états acceptants $F = \{q_1 (\text{ENTIER}), q_3 (\text{REEL})\}$.

```mermaid
stateDiagram-v2
    [*] --> q0
    q0 --> q1 : "[0-9]"
    q1 --> q1 : "[0-9]"
    q1 --> q2 : "."
    q2 --> q3 : "[0-9]"
    q3 --> q3 : "[0-9]"
    q1 --> [*] : "autre sauf '.' (ENTIER)"
    q3 --> [*] : "autre (REEL)"
```

### Automate 3 — Affectation (`<-`) et caractère isolé `<`

Expression régulière : `<-`. Si `<` n'est pas suivi de `-`, aucun motif d'opérateur ne correspond et la règle `.` signale un caractère interdit.

- États : $Q = \{q_0, q_1, q_2\}$, état initial $q_0$, état acceptant $F = \{q_2\}$.

```mermaid
stateDiagram-v2
    [*] --> q0
    q0 --> q1 : "<"
    q1 --> q2 : "-"
    q2 --> [*] : "accepte AFFECTATION"
```

### Automate 4 — Commentaire multi-lignes (`/* ... */`)

Implémenté dans `src/lexer.l` à l'aide de l'état exclusif `%x COMMENTAIRE_MULTI` afin de compter les sauts de ligne et de détecter un commentaire non fermé à la fin du fichier (`<<EOF>>`).

- États : $Q = \{q_0, q_1, q_2, q_3, q_4\}$, état initial $q_0$, état acceptant $F = \{q_4\}$.

```mermaid
stateDiagram-v2
    [*] --> q0
    q0 --> q1 : "/"
    q1 --> q2 : "*"
    q2 --> q2 : "tout sauf *"
    q2 --> q3 : "*"
    q3 --> q3 : "*"
    q3 --> q2 : "tout sauf * et /"
    q3 --> q4 : "/"
    q4 --> [*] : "commentaire ignore"
```

---

## 5. Implémentation (`src/lexer.l`) et compilation

Le fichier `src/lexer.l` inclut un mode autonome activé par `-DMODE_LEXER_DEMO` qui définit une table locale de codes de tokens, affiche chaque lexème reconnu (`Ligne X: TOKEN(lexeme)`) et retourne `0` si tout est valide ou `1` si au moins une erreur lexicale (`erreur_lexicale`) a été rencontrée.

### Commande de compilation et d'exécution

```bash
make demo-lex
./build/lex_demo < tests/semaine1/valides/gestion_notes.algo
```

Commande manuelle équivalente :

```bash
mkdir -p build
flex -DMODE_LEXER_DEMO -o build/lex_demo.c src/lexer.l
gcc -Wall -Wextra -g build/lex_demo.c -o build/lex_demo
```

---

## 6. Jeux de tests et résultats obtenus (Semaine 1)

Cinq fichiers de test vérifient l'analyseur lexical (3 valides et 2 invalides lexicaux) :

| Fichier | Type | Résultat attendu | Résultat obtenu | Code sortie |
|---|---|---|---|---|
| `tests/semaine1/valides/gestion_notes.algo` | Valide (Projet 4) | Tous les tokens reconnus | OK (`Moyenne(12, 16)` reconnu) | `0` |
| `tests/semaine1/valides/test1.algo` | Valide | Fonctions, procédures, chaînes, commentaires | OK | `0` |
| `tests/semaine1/valides/expressions_commentaires.algo` | Valide | Opérateurs, parenthèses, réels, commentaires | OK | `0` |
| `tests/semaine1/invalides/lex_caractere_interdit.algo` | Invalide lexical | Rejet du caractère `@` ligne 7 | `Ligne 7 \| Lexical \| Caractere interdit '@'` | `1` |
| `tests/semaine1/invalides/lex_chaine_non_fermee.algo` | Invalide lexical | Rejet chaîne non fermée ligne 8 | `Ligne 8 \| Lexical \| Chaine non fermee` | `1` |

### Extrait de démonstration — Projet 4 (`tests/semaine1/valides/gestion_notes.algo`, ligne 17 : `resultat <- Moyenne(12, 16);`)

```text
Ligne 17: IDENTIFIANT(resultat)
Ligne 17: AFFECTATION(<-)
Ligne 17: IDENTIFIANT(Moyenne)
Ligne 17: PAREN_OUVRANTE(()
Ligne 17: ENTIER(12)
Ligne 17: VIRGULE(,)
Ligne 17: ENTIER(16)
Ligne 17: PAREN_FERMANTE())
Ligne 17: POINT_VIRGULE(;)
```

### Extrait de démonstration — Caractère interdit (`tests/semaine1/invalides/lex_caractere_interdit.algo`)

```text
Ligne 7: IDENTIFIANT(x)
Ligne 7: AFFECTATION(<-)
Ligne 7: ENTIER(10)
Ligne 7 | Lexical | Caractere interdit '@'
Ligne 7: ENTIER(2)
Ligne 7: POINT_VIRGULE(;)
```
