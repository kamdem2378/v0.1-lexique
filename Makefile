# Compilateur C et options d'avertissement / débogage
CC = gcc
CFLAGS = -Wall -Wextra -g

# Dossiers du projet
SRC_DIR = src
BUILD_DIR = build
TARGET = compilateur

# Cible par défaut : compile le mini-compilateur complet
all: $(TARGET)

# Édition de liens entre parser.tab.c, lex.yy.c et symbol_table.c
$(TARGET): $(BUILD_DIR)/parser.tab.c $(BUILD_DIR)/lex.yy.c $(SRC_DIR)/symbol_table.c
	$(CC) $(CFLAGS) -I$(SRC_DIR) -I$(BUILD_DIR) $^ -o $@

# Génération de l'analyseur syntaxique et de l'en-tête parser.tab.h avec Bison
$(BUILD_DIR)/parser.tab.c $(BUILD_DIR)/parser.tab.h: $(SRC_DIR)/parser.y
	mkdir -p $(BUILD_DIR)
	bison -d -o $(BUILD_DIR)/parser.tab.c $<

# Génération de l'analyseur lexical avec Flex (dépend de parser.tab.h)
$(BUILD_DIR)/lex.yy.c: $(SRC_DIR)/lexer.l $(BUILD_DIR)/parser.tab.h
	mkdir -p $(BUILD_DIR)
	flex -o $@ $<

# Cible optionnelle pour tester uniquement le lexer (Semaine 1)
demo-lex:
	mkdir -p $(BUILD_DIR)
	flex -DMODE_LEXER_DEMO -o $(BUILD_DIR)/lex_demo.c $(SRC_DIR)/lexer.l
	$(CC) $(CFLAGS) $(BUILD_DIR)/lex_demo.c -o $(BUILD_DIR)/lex_demo

# Exécution automatisée de tous les tests (Semaine 1, Semaine 2, Semaine 3)
test: all demo-lex
	@for f in tests/semaine1/valides/*.algo; do ./build/lex_demo < "$$f" >/dev/null || exit 1; done
	@for f in tests/semaine1/invalides/*.algo; do if ./build/lex_demo < "$$f" >/dev/null 2>&1; then exit 1; fi; done
	@for f in tests/semaine2/valides/*.algo; do ./$(TARGET) < "$$f" >/dev/null || exit 1; done
	@for f in tests/semaine2/invalides/*.algo; do if ./$(TARGET) < "$$f" >/dev/null 2>&1; then exit 1; fi; done
	@for f in tests/semaine3/valides/*.algo; do ./$(TARGET) < "$$f" >/dev/null || exit 1; done
	@for f in tests/semaine3/invalides/*.algo; do if ./$(TARGET) < "$$f" >/dev/null 2>&1; then exit 1; fi; done
	@echo "Tous les tests (S1: 5, S2: 10, S3: 15) ont reussi !"

# Nettoyage des fichiers générés
clean:
	rm -rf $(BUILD_DIR) $(TARGET)

.PHONY: all demo-lex test clean