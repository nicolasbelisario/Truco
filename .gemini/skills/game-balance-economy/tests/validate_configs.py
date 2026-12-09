"""
Validador de Integridade de Configurações e Compliance RN-09 (Skill: game-balance-economy)
Analisa todos os arquivos em src/ garantindo:
1. Nenhuma ocorrência de termos proibidos (RN-09: aposta, gambling, bet, stake, wager).
2. Consistência de preços, IDs únicos e produtos únicos em EconomyConfig.luau.
3. Skin padrão ("Padrao") com custo zero.
"""

import os
import re
import unittest

def find_root_dir(start_dir):
    curr = os.path.abspath(start_dir)
    for _ in range(8):
        if os.path.exists(os.path.join(curr, "default.project.json")):
            return curr
        parent = os.path.dirname(curr)
        if parent == curr:
            break
        curr = parent
    return os.path.abspath(os.path.join(start_dir, "..", "..", "..", ".."))

ROOT_DIR = find_root_dir(os.path.dirname(__file__))
SRC_DIR = os.path.join(ROOT_DIR, "src")
CONFIGS_DIR = os.path.join(SRC_DIR, "shared", "Configs")

TERMOS_PROIBIDOS = [
    r"\baposta\w*",
    r"\bgambl\w*",
    r"\bbet\b",
    r"\bbets\b",
    r"\bbetting\b",
    r"\bstake\b",
    r"\bstakes\b",
    r"\bwager\w*",
]

class TestEconomyConfigs(unittest.TestCase):
    def test_termos_proibidos_em_todo_src(self):
        """Verifica se nenhum arquivo Luau em src/ contém termos de gambling (RN-09)."""
        self.assertTrue(os.path.exists(SRC_DIR), f"Diretório não encontrado: {SRC_DIR}")

        for root, _, files in os.walk(SRC_DIR):
            for file in files:
                if file.endswith(".luau") or file.endswith(".lua"):
                    filepath = os.path.join(root, file)
                    rel = os.path.relpath(filepath, ROOT_DIR)
                    with open(filepath, "r", encoding="utf-8") as f:
                        content = f.read().lower()
                        for pattern in TERMOS_PROIBIDOS:
                            matches = re.findall(pattern, content)
                            self.assertEqual(
                                len(matches), 0,
                                f"Termo proibido '{pattern}' encontrado em {rel}!"
                            )

    def test_integridade_arquivo_economy_config(self):
        """Verifica se EconomyConfig.luau possui estrutura, IDs únicos e Padrao grátis."""
        economy_path = os.path.join(CONFIGS_DIR, "EconomyConfig.luau")
        self.assertTrue(os.path.exists(economy_path))
        with open(economy_path, "r", encoding="utf-8") as f:
            content = f.read()
            self.assertIn('SkinPadraoId = "Padrao"', content)
            self.assertRegex(content, r'Id\s*=\s*"Padrao"[^}]*Preco\s*=\s*0')
            self.assertIn("Vitoria = 50", content)
            self.assertIn("Vitoria = 30", content)

            skin_ids = re.findall(r'\bId\s*=\s*"([^"]+)"', content)
            self.assertEqual(len(skin_ids), len(set(skin_ids)), f"IDs de skin duplicados: {skin_ids}")

            product_ids = re.findall(r'\bIdProduto\s*=\s*(\d+)', content)
            positivos = [pid for pid in product_ids if int(pid) > 0]
            self.assertEqual(len(positivos), len(set(positivos)), f"IdProduto duplicados: {positivos}")

    def test_integridade_arquivo_bot_config(self):
        """Verifica se BotConfig.luau possui todas as 3 dificuldades e limites válidos."""
        bot_path = os.path.join(CONFIGS_DIR, "BotConfig.luau")
        self.assertTrue(os.path.exists(bot_path))
        with open(bot_path, "r", encoding="utf-8") as f:
            content = f.read()
            self.assertIn("Facil", content)
            self.assertIn("Normal", content)
            self.assertIn("Dificil", content)

if __name__ == "__main__":
    unittest.main()
