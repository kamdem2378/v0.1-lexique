%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "symbol_table.h"

/* Fonctions et compteurs provenant du lexer */
extern int yylex(void);
extern int yylineno_local;
extern int erreur_lexicale;

/* Compteurs globaux d'erreurs */
int nb_erreurs_syntaxiques = 0;
int nb_erreurs_semantiques = 0;

/* Contexte du sous-programme courant pour vérifier l'instruction Retourner */
static int dans_sous_programme = 0;
static int est_procedure_courante = 0;
static int a_retourne_courant = 0;
static TypeAlgo type_retour_courant = TYPE_VOID;
static char *nom_sous_prog_courant = NULL;

/* Structure permettant de transporter les types des arguments lors d'un appel */
#define MAX_ARGS 64
typedef struct {
    int count;
    TypeAlgo types[MAX_ARGS];
} ListeArgs;

static void ajouter_arg(ListeArgs *liste, TypeAlgo t) {
    if (liste->count < MAX_ARGS) {
        liste->types[liste->count++] = t;
    }
}

/* Fonction appelée automatiquement par Bison en cas d'erreur de syntaxe */
void yyerror(const char *s) {
    nb_erreurs_syntaxiques++;
    fprintf(stderr, "Ligne %d | Syntaxique | %s\n", yylineno_local, s);
}

/* Vérifie la compatibilité de type lors d'une affectation ou d'un retour */
static int affectation_valide(TypeAlgo cible, TypeAlgo source) {
    if (cible == TYPE_INCONNU || source == TYPE_INCONNU) return 1;
    if (cible == source) return 1;
    /* Conversion implicite Entier vers Reel autorisée */
    if (cible == TYPE_REEL && source == TYPE_ENTIER) return 1;
    return 0;
}

/* Détermine le type résultant d'une opération arithmétique (+, -, *) */
static TypeAlgo type_arithmetique(TypeAlgo a, TypeAlgo b) {
    if (a == TYPE_INCONNU || b == TYPE_INCONNU) return TYPE_INCONNU;
    if (a == TYPE_REEL || b == TYPE_REEL) return TYPE_REEL;
    return TYPE_ENTIER;
}
%}

/* Types des valeurs sémantiques associées aux tokens et non-terminaux */
%union {
    int ival;
    double fval;
    char *sval;
    TypeAlgo type_algo;
    struct {
        int count;
        TypeAlgo types[64];
    } args;
    struct {
        int count;
        char *names[64];
        int lines[64];
    } idents;
}

/* Déclaration des tokens (terminaux) */
%token ALGORITHME VARIABLES DEBUT FIN
%token FONCTION FINFONCTION PROCEDURE FINPROCEDURE RETOURNER
%token LIRE ECRIRE ENTIER_KW REEL_KW
%token AFFECTATION PAREN_OUVRANTE PAREN_FERMANTE
%token VIRGULE DEUX_POINTS POINT_VIRGULE
%token PLUS MOINS MULT DIV
%token <ival> ENTIER
%token <fval> REEL
%token <sval> IDENTIFIANT CHAINE_LIT

/* Types des non-terminaux */
%type <type_algo> type_base expr terme facteur appel_fonction
%type <args> liste_args args_opt
%type <idents> ident_liste

/* Priorités et associativités des opérateurs arithmétiques */
%left PLUS MOINS
%left MULT DIV
%right UMOINS

/* Axiome de la grammaire */
%start programme

%%

/* Structure générale : en-tête, sous-programmes, variables globales, bloc principal */
programme:
    ALGORITHME IDENTIFIANT sous_programmes_opt bloc_variables_opt bloc_principal
;

sous_programmes_opt:
    /* vide */
  | sous_programmes_opt sous_programme
;

sous_programme:
    declaration_fonction
  | declaration_procedure
;

/* Déclaration d'une fonction avec type de retour */
declaration_fonction:
    FONCTION IDENTIFIANT
    {
        free(nom_sous_prog_courant);
        nom_sous_prog_courant = strdup($2);
        ajouter_symbole($2, SYM_FONCTION, TYPE_INCONNU, yylineno_local);
        entrer_portee();
        dans_sous_programme = 1;
        est_procedure_courante = 0;
        a_retourne_courant = 0;
    }
    PAREN_OUVRANTE params_opt PAREN_FERMANTE DEUX_POINTS type_base
    {
        Symbole *sp = rechercher_sous_programme(nom_sous_prog_courant);
        if (sp) sp->type = $8;
        type_retour_courant = $8;
    }
    bloc_variables_opt DEBUT instructions_opt FINFONCTION
    {
        if (!a_retourne_courant) {
            fprintf(stderr, "Ligne %d | Semantique | Fonction '%s' sans instruction Retourner\n",
                    yylineno_local, $2);
            nb_erreurs_semantiques++;
        }
        sortir_portee();
        dans_sous_programme = 0;
        type_retour_courant = TYPE_VOID;
        free($2);
    }
;

/* Déclaration d'une procédure (pas de type de retour) */
declaration_procedure:
    PROCEDURE IDENTIFIANT
    {
        free(nom_sous_prog_courant);
        nom_sous_prog_courant = strdup($2);
        ajouter_symbole($2, SYM_PROCEDURE, TYPE_VOID, yylineno_local);
        entrer_portee();
        dans_sous_programme = 1;
        est_procedure_courante = 1;
        type_retour_courant = TYPE_VOID;
    }
    PAREN_OUVRANTE params_opt PAREN_FERMANTE bloc_variables_opt DEBUT instructions_opt FINPROCEDURE
    {
        sortir_portee();
        dans_sous_programme = 0;
        est_procedure_courante = 0;
        free($2);
    }
;

/* Liste des paramètres formels */
params_opt:
    /* vide */
  | liste_params
;

liste_params:
    parametre
  | liste_params VIRGULE parametre
;

parametre:
    IDENTIFIANT DEUX_POINTS type_base
    {
        ajouter_symbole($1, SYM_PARAMETRE, $3, yylineno_local);
        ajouter_parametre_fonction(nom_sous_prog_courant, $3);
        free($1);
    }
  | IDENTIFIANT
    {
        fprintf(stderr, "Ligne %d | Semantique | Parametre '%s' sans type interdit\n", yylineno_local, $1);
        nb_erreurs_semantiques++;
        free($1);
    }
;

/* Bloc des déclarations de variables */
bloc_variables_opt:
    /* vide */
  | VARIABLES declarations
;

declarations:
    declaration
  | declarations declaration
;

declaration:
    ident_liste DEUX_POINTS type_base POINT_VIRGULE
    {
        for (int i = 0; i < $1.count; i++) {
            ajouter_symbole($1.names[i], SYM_VARIABLE, $3, $1.lines[i]);
            free($1.names[i]);
        }
    }
;

ident_liste:
    IDENTIFIANT
    {
        $$.count = 0;
        $$.names[$$.count] = $1;
        $$.lines[$$.count] = yylineno_local;
        $$.count++;
    }
  | ident_liste VIRGULE IDENTIFIANT
    {
        $$ = $1;
        if ($$.count < 64) {
            $$.names[$$.count] = $3;
            $$.lines[$$.count] = yylineno_local;
            $$.count++;
        } else {
            free($3);
        }
    }
;

type_base:
    ENTIER_KW { $$ = TYPE_ENTIER; }
  | REEL_KW   { $$ = TYPE_REEL; }
;

/* Corps principal de l'algorithme */
bloc_principal:
    DEBUT instructions_opt FIN
;

instructions_opt:
    /* vide */
  | instructions_opt instruction
;

instruction:
    affectation POINT_VIRGULE
  | appel_procedure POINT_VIRGULE
  | lecture POINT_VIRGULE
  | ecriture POINT_VIRGULE
  | retour POINT_VIRGULE
;

/* Affectation : verifie que la variable existe et que les types sont compatibles */
affectation:
    IDENTIFIANT AFFECTATION expr
    {
        Symbole *s = rechercher_symbole($1);
        if (!s) {
            fprintf(stderr, "Ligne %d | Semantique | Variable '%s' non declaree\n", yylineno_local, $1);
            nb_erreurs_semantiques++;
        } else if (s->nature == SYM_FONCTION || s->nature == SYM_PROCEDURE) {
            fprintf(stderr, "Ligne %d | Semantique | Affectation impossible sur le sous-programme '%s'\n", yylineno_local, $1);
            nb_erreurs_semantiques++;
        } else if (!affectation_valide(s->type, $3)) {
            fprintf(stderr, "Ligne %d | Semantique | Affectation incompatible vers '%s' (%s <- %s)\n",
                    yylineno_local, $1, nom_type(s->type), nom_type($3));
            nb_erreurs_semantiques++;
        }
        free($1);
    }
;

/* Appel d'une procédure en tant qu'instruction */
appel_procedure:
    IDENTIFIANT PAREN_OUVRANTE args_opt PAREN_FERMANTE
    {
        TypeAlgo ret = TYPE_VOID;
        verifier_appel($1, $3.count, $3.types, &ret, yylineno_local);
        free($1);
    }
;

/* Appel d'une fonction dans une expression */
appel_fonction:
    IDENTIFIANT PAREN_OUVRANTE args_opt PAREN_FERMANTE
    {
        Symbole *sp = rechercher_sous_programme($1);
        if (sp && sp->nature == SYM_PROCEDURE) {
            fprintf(stderr, "Ligne %d | Semantique | Appel de la procedure '%s' interdit dans une expression\n",
                    yylineno_local, $1);
            nb_erreurs_semantiques++;
            $$ = TYPE_INCONNU;
        } else {
            TypeAlgo ret = TYPE_INCONNU;
            verifier_appel($1, $3.count, $3.types, &ret, yylineno_local);
            $$ = ret;
        }
        free($1);
    }
;

args_opt:
    { $$.count = 0; }
  | liste_args { $$ = $1; }
;

liste_args:
    expr
    {
        $$.count = 0;
        ajouter_arg((ListeArgs *)&$$, $1);
    }
  | liste_args VIRGULE expr
    {
        $$ = $1;
        ajouter_arg((ListeArgs *)&$$, $3);
    }
;

/* Entrées / sorties */
lecture:
    LIRE PAREN_OUVRANTE IDENTIFIANT PAREN_FERMANTE
    {
        Symbole *s = rechercher_symbole($3);
        if (!s) {
            fprintf(stderr, "Ligne %d | Semantique | Variable '%s' non declaree dans Lire\n", yylineno_local, $3);
            nb_erreurs_semantiques++;
        } else if (s->nature == SYM_FONCTION || s->nature == SYM_PROCEDURE) {
            fprintf(stderr, "Ligne %d | Semantique | Lecture impossible dans le sous-programme '%s'\n",
                    yylineno_local, $3);
            nb_erreurs_semantiques++;
        }
        free($3);
    }
;

ecriture:
    ECRIRE PAREN_OUVRANTE expr PAREN_FERMANTE
  | ECRIRE PAREN_OUVRANTE CHAINE_LIT PAREN_FERMANTE
;

/* Retourner une valeur : interdit dans une procédure et dans le bloc principal */
retour:
    RETOURNER expr
    {
        if (!dans_sous_programme) {
            fprintf(stderr, "Ligne %d | Semantique | 'Retourner' hors d'un sous-programme\n", yylineno_local);
            nb_erreurs_semantiques++;
        } else if (est_procedure_courante) {
            fprintf(stderr, "Ligne %d | Semantique | Interdiction de Retourner une valeur dans une Procedure\n", yylineno_local);
            nb_erreurs_semantiques++;
        } else {
            a_retourne_courant = 1;
            if (!affectation_valide(type_retour_courant, $2)) {
                fprintf(stderr, "Ligne %d | Semantique | Type de retour incompatible (%s attendu, %s recu)\n",
                        yylineno_local, nom_type(type_retour_courant), nom_type($2));
                nb_erreurs_semantiques++;
            }
        }
    }
;

/* Expressions arithmétiques */
expr:
    expr PLUS expr   { $$ = type_arithmetique($1, $3); }
  | expr MOINS expr  { $$ = type_arithmetique($1, $3); }
  | expr MULT expr   { $$ = type_arithmetique($1, $3); }
  | expr DIV expr    { $$ = TYPE_REEL; }
  | MOINS expr %prec UMOINS
    {
        $$ = $2;
    }
  | PAREN_OUVRANTE expr PAREN_FERMANTE
    {
        $$ = $2;
    }
  | terme
    {
        $$ = $1;
    }
;

terme:
    facteur { $$ = $1; }
;

facteur:
    ENTIER { $$ = TYPE_ENTIER; }
  | REEL   { $$ = TYPE_REEL; }
  | appel_fonction { $$ = $1; }
  | IDENTIFIANT
    {
        Symbole *s = rechercher_symbole($1);
        if (!s) {
            fprintf(stderr, "Ligne %d | Semantique | Identifiant '%s' non declare\n", yylineno_local, $1);
            nb_erreurs_semantiques++;
            $$ = TYPE_INCONNU;
        } else if (s->nature == SYM_FONCTION || s->nature == SYM_PROCEDURE) {
            fprintf(stderr, "Ligne %d | Semantique | Sous-programme '%s' utilise sans appel\n", yylineno_local, $1);
            nb_erreurs_semantiques++;
            $$ = TYPE_INCONNU;
        } else {
            $$ = s->type;
        }
        free($1);
    }
;

%%

/* Point d'entrée principal du vérificateur */
int main(void) {
    init_table();

    /* Lancement de l'analyse lexicale et syntaxique */
    if (yyparse() != 0 || erreur_lexicale || nb_erreurs_syntaxiques > 0) {
        printf("Analyse lexicale : %s\n", erreur_lexicale ? "ECHEC" : "OK");
        printf("Analyse syntaxique : ECHEC\n");
        printf("ALGORITHME INVALIDE\n");
        liberer_table();
        free(nom_sous_prog_courant);
        nom_sous_prog_courant = NULL;
        return 1;
    }

    printf("Analyse lexicale : OK\n");
    printf("Analyse syntaxique : OK\n");

    /* Verdict sémantique */
    if (nb_erreurs_semantiques > 0) {
        printf("Analyse semantique : ECHEC\n");
        printf("ALGORITHME INVALIDE\n");
        liberer_table();
        free(nom_sous_prog_courant);
        nom_sous_prog_courant = NULL;
        return 1;
    }

    printf("Analyse semantique : OK\n");
    printf("ALGORITHME VALIDE\n");
    afficher_table();
    liberer_table();
    free(nom_sous_prog_courant);
    nom_sous_prog_courant = NULL;
    return 0;
}