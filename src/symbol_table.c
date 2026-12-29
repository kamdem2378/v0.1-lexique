#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "symbol_table.h"

/* Tête de la liste chaînée contenant tous les symboles actifs */
static Symbole *tete = NULL;

/* Archive des symboles locaux sortis de portée (pour l'affichage final par portée) */
static Symbole *archive_locaux = NULL;

/* Niveau de portée actuel (0 = global, 1+ = intérieur d'une fonction/procédure) */
static int portee_courante = 0;

/* Compteur global d'erreurs sémantiques défini dans parser.y */
extern int nb_erreurs_semantiques;

/* Duplique une chaîne de caractères (équivalent portable de strdup) */
static char *dup_str(const char *s) {
    char *copie = malloc(strlen(s) + 1);
    if (copie) {
        strcpy(copie, s);
    }
    return copie;
}

/* Convertit un TypeAlgo en texte lisible pour les messages d'erreur */
const char *nom_type(TypeAlgo t) {
    switch (t) {
        case TYPE_ENTIER: return "Entier";
        case TYPE_REEL:   return "Reel";
        case TYPE_VOID:   return "Void";
        default:          return "Inconnu";
    }
}

/* Libère une liste chaînée de symboles */
static void liberer_liste(Symbole *cour) {
    while (cour != NULL) {
        Symbole *suiv = cour->suivant;
        free(cour->nom);
        free(cour->params_types);
        free(cour);
        cour = suiv;
    }
}

/* Réinitialise complètement la table des symboles */
void init_table(void) {
    liberer_table();
    tete = NULL;
    archive_locaux = NULL;
    portee_courante = 0;
}

/* Entre dans une nouvelle portée (début d'une fonction ou procédure) */
void entrer_portee(void) {
    portee_courante++;
}

/* Quitte la portée courante et archive ses symboles locaux hors des recherches actives */
void sortir_portee(void) {
    Symbole *cour = tete;
    Symbole *prev = NULL;

    while (cour != NULL) {
        if (cour->portee == portee_courante) {
            Symbole *a_deplacer = cour;
            if (prev == NULL) {
                tete = cour->suivant;
            } else {
                prev->suivant = cour->suivant;
            }
            cour = cour->suivant;
            /* Conservé pour l'affichage final des portées locales */
            a_deplacer->suivant = archive_locaux;
            archive_locaux = a_deplacer;
        } else {
            prev = cour;
            cour = cour->suivant;
        }
    }

    if (portee_courante > 0) {
        portee_courante--;
    }
}

/* Recherche un symbole uniquement dans une portée précise (évite les doublons locaux) */
static Symbole *rechercher_dans_portee(const char *nom, int portee) {
    for (Symbole *s = tete; s != NULL; s = s->suivant) {
        if (s->portee == portee && strcmp(s->nom, nom) == 0) {
            return s;
        }
    }
    return NULL;
}

/* Ajoute un nouveau symbole dans la portée courante */
int ajouter_symbole(const char *nom, NatureSymbole nature, TypeAlgo type, int ligne) {
    /* Interdit la double déclaration dans la même portée */
    if (rechercher_dans_portee(nom, portee_courante) != NULL) {
        fprintf(stderr, "Ligne %d | Semantique | Double declaration de '%s' dans la meme portee\n", ligne, nom);
        nb_erreurs_semantiques++;
        return 0;
    }

    Symbole *s = calloc(1, sizeof(Symbole));
    if (!s) {
        return 0;
    }
    s->nom = dup_str(nom);
    s->nature = nature;
    s->type = type;
    s->portee = portee_courante;
    s->nb_params = 0;
    s->params_types = NULL;

    /* Insertion en tête de liste */
    s->suivant = tete;
    tete = s;
    return 1;
}

/* Enregistre le type d'un paramètre dans la signature d'une fonction ou procédure */
int ajouter_parametre_fonction(const char *nom_sous_prog, TypeAlgo type_param) {
    Symbole *sp = rechercher_sous_programme(nom_sous_prog);
    if (!sp) {
        return 0;
    }
    TypeAlgo *nouveau = realloc(sp->params_types, (size_t)(sp->nb_params + 1) * sizeof(TypeAlgo));
    if (!nouveau) {
        return 0;
    }
    sp->params_types = nouveau;
    sp->params_types[sp->nb_params] = type_param;
    sp->nb_params++;
    return 1;
}

/* Recherche un symbole en partant de la portée la plus interne vers la portée globale */
Symbole *rechercher_symbole(const char *nom) {
    for (int p = portee_courante; p >= 0; p--) {
        Symbole *s = rechercher_dans_portee(nom, p);
        if (s != NULL) {
            return s;
        }
    }
    return NULL;
}

/* Recherche une fonction ou une procédure par son nom */
Symbole *rechercher_sous_programme(const char *nom) {
    for (Symbole *s = tete; s != NULL; s = s->suivant) {
        if ((s->nature == SYM_FONCTION || s->nature == SYM_PROCEDURE) && strcmp(s->nom, nom) == 0) {
            return s;
        }
    }
    return NULL;
}

/* Vérifie si un argument passé lors d'un appel est compatible avec le type attendu */
static int type_compatible_arg(TypeAlgo attendu, TypeAlgo recu) {
    if (attendu == TYPE_INCONNU || recu == TYPE_INCONNU) {
        return 1;
    }
    if (attendu == recu) {
        return 1;
    }
    /* Conversion implicite Entier -> Reel autorisée */
    if (attendu == TYPE_REEL && recu == TYPE_ENTIER) {
        return 1;
    }
    return 0;
}

/* Contrôle l'existence du sous-programme, le nombre d'arguments et leurs types */
int verifier_appel(const char *nom, int nb_args, TypeAlgo *args_types, TypeAlgo *type_retour, int ligne) {
    Symbole *sp = rechercher_sous_programme(nom);
    if (!sp) {
        fprintf(stderr, "Ligne %d | Semantique | Appel a un sous-programme inconnu '%s'\n", ligne, nom);
        nb_erreurs_semantiques++;
        if (type_retour) *type_retour = TYPE_INCONNU;
        return 0;
    }

    /* Vérification du nombre d'arguments */
    if (nb_args != sp->nb_params) {
        fprintf(stderr,
                "Ligne %d | Semantique | Appel incorrect de '%s' : %d parametre(s) attendu(s), %d recu(s)\n",
                ligne, nom, sp->nb_params, nb_args);
        nb_erreurs_semantiques++;
        if (type_retour) *type_retour = sp->type;
        return 0;
    }

    /* Vérification du type de chaque argument */
    int ok = 1;
    for (int i = 0; i < nb_args; i++) {
        TypeAlgo recu = args_types ? args_types[i] : TYPE_INCONNU;
        if (!type_compatible_arg(sp->params_types[i], recu)) {
            fprintf(stderr,
                    "Ligne %d | Semantique | Argument %d de '%s' incompatible : %s attendu, %s recu\n",
                    ligne, i + 1, nom, nom_type(sp->params_types[i]), nom_type(recu));
            nb_erreurs_semantiques++;
            ok = 0;
        }
    }

    if (type_retour) {
        *type_retour = sp->type;
    }
    return ok;
}

/* Affiche une ligne formatée pour un symbole et sa signature éventuelle */
static void afficher_symbole(const Symbole *s) {
    const char *nature_str =
        s->nature == SYM_FONCTION ? "Fonction" :
        s->nature == SYM_PROCEDURE ? "Procedure" :
        s->nature == SYM_PARAMETRE ? "Parametre" : "Variable";

    printf("Nom=%-14s | Nature=%-9s | Type=%-7s | Portee=%d",
           s->nom, nature_str, nom_type(s->type), s->portee);

    if (s->nature == SYM_FONCTION || s->nature == SYM_PROCEDURE) {
        printf(" | Signature=(");
        for (int i = 0; i < s->nb_params; i++) {
            printf("%s%s", i > 0 ? ", " : "", nom_type(s->params_types[i]));
        }
        printf(") -> %s", nom_type(s->type));
    }
    printf("\n");
}

/* Affiche le contenu de la table des symboles par portée et les signatures */
void afficher_table(void) {
    printf("\n--- Table des symboles (portee globale et signatures) ---\n");
    for (Symbole *s = tete; s != NULL; s = s->suivant) {
        afficher_symbole(s);
    }
    if (archive_locaux != NULL) {
        printf("--- Symboles locaux et parametres (portees locales) ---\n");
        for (Symbole *s = archive_locaux; s != NULL; s = s->suivant) {
            afficher_symbole(s);
        }
    }
}

/* Libère toute la mémoire allouée pour la table */
void liberer_table(void) {
    liberer_liste(tete);
    liberer_liste(archive_locaux);
    tete = NULL;
    archive_locaux = NULL;
}