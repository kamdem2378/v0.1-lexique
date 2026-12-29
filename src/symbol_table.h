#ifndef SYMBOL_TABLE_H
#define SYMBOL_TABLE_H

/* Types de données gérés par notre pseudo-langage */
typedef enum {
    TYPE_INCONNU = 0, /* Utilisé temporairement ou en cas d'erreur */
    TYPE_ENTIER,      /* Type Entier */
    TYPE_REEL,        /* Type Reel */
    TYPE_VOID         /* Type de retour des procédures (aucune valeur) */
} TypeAlgo;

/* Nature d'une entrée dans la table des symboles */
typedef enum {
    SYM_VARIABLE,     /* Variable globale ou locale */
    SYM_PARAMETRE,    /* Paramètre formel d'une fonction ou procédure */
    SYM_FONCTION,     /* Sous-programme qui retourne une valeur */
    SYM_PROCEDURE     /* Sous-programme sans valeur de retour */
} NatureSymbole;

/* Structure représentant un symbole (liste chaînée) */
typedef struct Symbole {
    char *nom;                 /* Identifiant (nom de la variable / fonction) */
    NatureSymbole nature;      /* Variable, paramètre, fonction ou procédure */
    TypeAlgo type;             /* Type de la variable ou type de retour */
    int portee;                /* Niveau de portée : 0 = global, 1 = local */
    int nb_params;             /* Nombre de paramètres (pour fonctions/procédures) */
    TypeAlgo *params_types;    /* Tableau dynamique des types des paramètres */
    struct Symbole *suivant;   /* Pointeur vers le symbole suivant */
} Symbole;

/* Initialisation et gestion des portées */
void init_table(void);
void entrer_portee(void);
void sortir_portee(void);

/* Insertion et recherche */
int ajouter_symbole(const char *nom, NatureSymbole nature, TypeAlgo type, int ligne);
int ajouter_parametre_fonction(const char *nom_sous_prog, TypeAlgo type_param);
Symbole *rechercher_symbole(const char *nom);
Symbole *rechercher_sous_programme(const char *nom);

/* Vérification sémantique d'un appel de fonction ou de procédure */
int verifier_appel(const char *nom, int nb_args, TypeAlgo *args_types, TypeAlgo *type_retour, int ligne);

/* Utilitaires d'affichage et de libération mémoire */
const char *nom_type(TypeAlgo t);
void afficher_table(void);
void liberer_table(void);

#endif