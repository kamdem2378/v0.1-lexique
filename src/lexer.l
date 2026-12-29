%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* En mode normal, les codes de tokens viennent de Bison (parser.tab.h) */
#ifndef MODE_LEXER_DEMO
#include "symbol_table.h"
#include "parser.tab.h"
#endif

/* Compteur de lignes courant pour les messages d'erreur */
int yylineno_local = 1;
/* Drapeau mis à 1 si au moins une erreur lexicale est détectée */
int erreur_lexicale = 0;
/* Mémorise la ligne d'ouverture d'un commentaire ou d'une chaîne non fermés */
static int ligne_debut_bloc = 0;

/* Mode autonome de démonstration (Semaine 1) */
#ifdef MODE_LEXER_DEMO
typedef union {
    int ival;
    double fval;
    char *sval;
} YYSTYPE;
YYSTYPE yylval;

enum {
    ALGORITHME = 258, VARIABLES, DEBUT, FIN,
    FONCTION, FINFONCTION, PROCEDURE, FINPROCEDURE, RETOURNER,
    LIRE, ECRIRE, ENTIER_KW, REEL_KW,
    AFFECTATION, PAREN_OUVRANTE, PAREN_FERMANTE,
    VIRGULE, DEUX_POINTS, POINT_VIRGULE,
    PLUS, MOINS, MULT, DIV,
    ENTIER, REEL, IDENTIFIANT, CHAINE_LIT
};

static void afficher_token(const char *nom, const char *lexeme) {
    printf("Ligne %d: %s(%s)\n", yylineno_local, nom, lexeme);
}
#define TOK(code, nom) do { afficher_token(nom, yytext); return (code); } while (0)
#else
#define TOK(code, nom) return (code)
#endif
%}

/* Évite d'avoir à écrire yywrap() et supprime les avertissements yyunput/input inutilisés */
%option noyywrap nounput noinput

/* États exclusifs pour analyser proprement les commentaires et chaînes */
%x COMMENTAIRE_MULTI
%x CHAINE

/* Définitions régulières réutilisables */
DIGIT       [0-9]
ID          [a-zA-Z_][a-zA-Z0-9_]*

%%
    /* Gestion des sauts de ligne et des espaces */
\n                      { yylineno_local++; }
[ \t\r]+                { /* Espaces, tabulations et retours chariot ignorés */ }

    /* Commentaire sur une seule ligne : ignoré jusqu'à la fin de la ligne */
"//".*                  { /* Commentaire ligne ignoré */ }

    /* Début d'un commentaire multi-lignes */
"/*"                    { ligne_debut_bloc = yylineno_local; BEGIN(COMMENTAIRE_MULTI); }
<COMMENTAIRE_MULTI>"*/" { BEGIN(INITIAL); /* Fin du commentaire multi-lignes */ }
<COMMENTAIRE_MULTI>\n   { yylineno_local++; }
<COMMENTAIRE_MULTI><<EOF>> {
                          erreur_lexicale = 1;
                          fprintf(stderr, "Ligne %d | Lexical | Commentaire multi-lignes non ferme\n", ligne_debut_bloc);
                          BEGIN(INITIAL);
                          yyterminate();
                        }
<COMMENTAIRE_MULTI>.    { /* Contenu du commentaire ignoré */ }

    /* Chaîne de caractères littérale entre guillemets */
\"                      { ligne_debut_bloc = yylineno_local; BEGIN(CHAINE); }
<CHAINE>\"              { BEGIN(INITIAL); TOK(CHAINE_LIT, "CHAINE_LIT"); }
<CHAINE>\\.            { /* Caractère échappé (ex: \" ou \\) */ }
<CHAINE>\n              {
                          erreur_lexicale = 1;
                          fprintf(stderr, "Ligne %d | Lexical | Chaine non fermee\n", ligne_debut_bloc);
                          yylineno_local++;
                          BEGIN(INITIAL);
                        }
<CHAINE><<EOF>>         {
                          erreur_lexicale = 1;
                          fprintf(stderr, "Ligne %d | Lexical | Chaine non fermee en fin de fichier\n", ligne_debut_bloc);
                          BEGIN(INITIAL);
                          yyterminate();
                        }
<CHAINE>.               { /* Caractère normal de la chaîne */ }

    /* Mots-clés du langage et du Projet 4 */
"Algorithme"            { TOK(ALGORITHME, "ALGORITHME"); }
"Variables"             { TOK(VARIABLES, "VARIABLES"); }
"Debut"                 { TOK(DEBUT, "DEBUT"); }
"Fin"                   { TOK(FIN, "FIN"); }
"Fonction"              { TOK(FONCTION, "FONCTION"); }
"FinFonction"           { TOK(FINFONCTION, "FINFONCTION"); }
"Procedure"             { TOK(PROCEDURE, "PROCEDURE"); }
"FinProcedure"          { TOK(FINPROCEDURE, "FINPROCEDURE"); }
"Retourner"             { TOK(RETOURNER, "RETOURNER"); }
"Lire"                  { TOK(LIRE, "LIRE"); }
"Ecrire"                { TOK(ECRIRE, "ECRIRE"); }
"Entier"                { TOK(ENTIER_KW, "ENTIER_KW"); }
"Reel"                  { TOK(REEL_KW, "REEL_KW"); }

    /* Opérateurs et séparateurs */
"<-"                    { TOK(AFFECTATION, "AFFECTATION"); }
"("                     { TOK(PAREN_OUVRANTE, "PAREN_OUVRANTE"); }
")"                     { TOK(PAREN_FERMANTE, "PAREN_FERMANTE"); }
","                     { TOK(VIRGULE, "VIRGULE"); }
":"                     { TOK(DEUX_POINTS, "DEUX_POINTS"); }
";"                     { TOK(POINT_VIRGULE, "POINT_VIRGULE"); }
"+"                     { TOK(PLUS, "PLUS"); }
"-"                     { TOK(MOINS, "MOINS"); }
"*"                     { TOK(MULT, "MULT"); }
"/"                     { TOK(DIV, "DIV"); }

    /* Constantes numériques et identifiants */
{DIGIT}+"."{DIGIT}+     { yylval.fval = atof(yytext); TOK(REEL, "REEL"); }
{DIGIT}+                { yylval.ival = atoi(yytext); TOK(ENTIER, "ENTIER"); }
{ID}                    { yylval.sval = strdup(yytext); TOK(IDENTIFIANT, "IDENTIFIANT"); }

    /* Tout autre caractère non reconnu est signalé comme erreur lexicale */
.                       {
                          erreur_lexicale = 1;
                          fprintf(stderr, "Ligne %d | Lexical | Caractere interdit '%s'\n", yylineno_local, yytext);
                        }
%%

/* Fonction main() utilisée uniquement pour tester le lexer seul (Semaine 1) */
#ifdef MODE_LEXER_DEMO
int main(void) {
    while (yylex() != 0) { }
    return erreur_lexicale ? 1 : 0;
}
#endif