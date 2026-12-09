# 20 — S6: tema isekai no molde + registro das ideias 2.5D

- **Data/Hora (UTC):** 2026-12-09 03:52 UTC
- **Branch/HEAD de partida:** main @ 8ec95b9
- **Escopo:** aplicar o tema isekai ao molde (`RoomScreen`) e registrar na documentação os pilares 2.5D, percurso e slots. Nenhuma mudança de geometria, banco, schema, dependências, workflows ou build.

## Entregue

### S6 — `feat(ui): tema isekai no molde (RoomScreen)`
- Nova paleta `IsekaiMoldColors` em `lib/theme/isekai_theme.dart`, com faces distintas, chão quente escuro, teto frio claro, colunas de pedra com borda dourada, plano de chão azul-noite, grade dourada discreta, seleção/observador em dourado.
- `RoomScreen` deixou de ter cores fixas: peças, colunas, planta e observador usam as constantes do tema.
- Grade do chão/paredes ficou um pouco mais discreta (lerp para o azul-noite em 0.14/0.24/0.40, antes 0.18/0.32/0.50), com as faces ainda distinguíveis.
- Colunas ganharam borda dourada; o restante das arestas usa o tom da face escurecido para o fundo.
- Título da AppBar passou a mostrar o `name` do Lugar; se vazio ou só espaços, mostra "Molde".
- Texto de dica, botões "Passo", "Planta"/"Andar" e "Remover coluna" herdam o tema e continuam legíveis (fundo azul-noite, texto claro, botões dourados).

Mapeamento de cores:

| Elemento | Antes | Depois |
|---|---|---|
| Parede da frente | `0xFF9DB4A8` (verde-menta) | `0xFF4A6B7C` (azul-aço) |
| Parede da direita | `0xFFC4A08C` (rosa-salmão) | `0xFF5A5378` (violeta acinzentado) |
| Parede de trás | `0xFFA5A1BC` (lilás) | `0xFF354C5C` (azul profundo) |
| Parede da esquerda | `0xFFCDBB8C` (bege) | `0xFF6A5E6E` (malva acinzentado) |
| Chão | `0xFF8F6A4C` (marrom claro) | `0xFF4A382B` (madeira/pedra escura) |
| Teto | `0xFFD9D5CA` (branco quente) | `0xFF8E9AAE` (cinza-azul claro) |
| Coluna (claro/escuro) | `0xFFB9C4CC` / `0xFF96A3AD` | `0xFF8C97A8` / `0xFF6E7A8C` |
| Borda da coluna | escurecida da face | dourado `0xCCD8B65A` |
| Fundo da planta | `0xFFD9D5CA` | `0xFF16203A` |
| Grade da planta | `0xFFA9A49A` | dourado translúcido `0x3DD8B65A` |
| Borda da planta | `0xFF4A3528` | dourado `0xFFD8B65A` |
| Coluna na planta | `0xFF5D6D79` | pedra `0xFF6E7A8C` |
| Coluna selecionada | `0xFFFFC107` | dourado `0xFFD8B65A` |
| Observador/direção | `0xFFC4412F` (vermelho) | dourado claro `0xFFE8D49A` |

- **Observação:** não há marcador de "peça com memória" (esfera verde-água) no código atual; nada a trocar nesse ponto.
- **Correção no caminho:** o primeiro `dart format` usou o estilo novo e inflou o diff de `RoomScreen` e do teste; os arquivos foram restaurados e as mudanças reaplicadas sem reformatar, mantendo o diff enxuto.

### Docs — `docs: registrar pilares 2.5D, percurso e slots`
- `docs/IDEIAS.md`: nova seção com os 4 pilares (geometria em camadas, slots dinâmicos, transições espaciais e semântica loci), as três ideias aprovadas (percurso numerado, camadas de profundidade, slots com sombra de contato), as ressalvas sobre recortes/foto única e o plano atualizado (S4 → S5 → S7 → Passo B v8 → Passo C).
- `ROADMAP.md`: S6 marcado como feito; próximos reordenados; Passo B aponta schema v8 caso o S4 não precise de schema, pois v7 já é das guias.
- `ARCHITECTURE.md`: sem mudança nesta etapa (nenhuma alteração estrutural).

## Testes

Contagem por parte (todas passando, executadas separadamente):

- `test/widget_test.dart`: **18**
- `test/perspective_guides_test.dart`: **7**
- `test/database_test.dart`: **8**
- `test/database_v7_test.dart`: **2**
- `test/database_migration_test.dart`: **1**
- `test/import_service_test.dart`: **17**
- `test/room_screen_test.dart`: **7**
- **Total: 60**

Cobertura nova em `room_screen_test.dart`:
- título da AppBar mostra o nome do ambiente; abas "Planta" e "Andar" continuam abrindo sem exceção;
- nome vazio/só espaços cai para "Molde".

## Validação

- `flutter analyze`: **No issues found** em cada um dos dois commits.
- Testes executados em partes; suíte inteira não foi rodada.

## Arquivos alterados

- S6: `lib/theme/isekai_theme.dart`, `lib/screens/room_screen.dart`, `test/room_screen_test.dart`.
- Docs: `docs/IDEIAS.md`, `ROADMAP.md`, este relatório.

## Fora de escopo / próximo

- Sem mudança de projeção, câmera, colisão, raycast, picking, medidas, lógica da planta ou persistência.
- Próximo: **S4** (chão pela perspectiva, com escala por profundidade e sombra de contato) → **S5** (andar na direção do VP) → **S7** (recorte na peça com slots) → **Passo B** (mundos e pastas; schema v8 se necessário) → **Passo C** (links, busca, grafo e percurso numerado).
