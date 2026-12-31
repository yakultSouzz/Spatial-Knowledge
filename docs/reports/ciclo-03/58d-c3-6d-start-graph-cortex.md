# Relatório 58d — C3.6d: Malha cortical densa, feixes radiais e leitura de cérebro

**Data:** 2026-12-31
**Ciclo:** 03
**Marco:** C3.6d
**Estado:** concluído (schema SQLite v20, backup `.zip` v16, dependências e chaves públicas preservados)

## Fase 0 — Diagnóstico e base

- Base publicada: `origin/main` em `bcda627 C3.6c: docs e relatorio 58c`, árvore limpa.
- A malha da C3.6c ainda era uma nuvem esparsa de elipsoides (80 pontos, k=2) e os nós principais apareciam apenas como micro-marcadores circulares na escala padrão.
- A C3.6d reaproveita `OrbitCamera`/`Vec3` de `lib/geometry/orbit_camera.dart`, sem novas dependências, sem alterar schema/backup e sem tocar em `Structure3DView`, `RoomScreen` ou outras telas.

## Implementação realizada

- **Malha cortical densa e paramétrica (`_BrainMesh`):** a geração aleatória foi substituída por uma distribuição determinística de **182 pontos 3D**:
  - córtex: 2 × 64 pontos em esfera de Fibonacci adaptada a elipsoide, com modulação de giros/sulcos (`gyri`) por senoides em latitude/longitude;
  - lobos temporais: 2 × 10 pontos em dois anéis paramétricos;
  - cerebelo estriado: 2 × 12 pontos em três faixas horizontais (`kind = 1`), formando estrias visíveis;
  - tronco encefálico: 10 pontos em cilindro afunilado (`kind = 2`).
- **Arestas curtas k-NN:** cada ponto conecta até 3 vizinhos mais próximos com limite de distância 0,30 (antes k=2/0,62), criando uma malha mais densa, curta e legível.
- **Feixes radiais e núcleo luminoso:** 43 fibras curvas saem do núcleo em `(0, -0,06, 0)` até pontos do córtex/cerebelo, ordenadas por profundidade e com baixa opacidade; o núcleo recebe halo radial pulsante em ouro/ciano e ponto central claro.
- **Cache em memória:** `_BrainMesh.instance` continua estático/determinístico; pontos, arestas e fibras são gerados uma única vez para manter o custo de quadro baixo.
- **Contorno e sulcos:** o contorno cerebral (trás/meio/frente), tronco e cerebelo ganharam camadas extras de glow controlado, mantendo baixa opacidade; os sulcos principais e a fissura receberam traço de glow e núcleo mais visível, projetados por `OrbitCamera`/`Vec3` e atenuados por profundidade.
- **Pitch e zoom confortáveis:** faixa de pitch restringida para `-4°..34°` (antes `-8°..55°`), reduzindo o achatamento extremo durante o arrasto vertical; o piso de zoom permanece em 0,82.
- **Micro-rótulos na escala padrão:** estruturas, ambientes e nós destacados agora exibem micro-rótulos de texto discretos já em `scale >= 0,86`, com até 14 caracteres, fonte 8,5 e pílula compacta; notas continuam como pontos até seleção/foco/zoom maior. A anticolisão tenta a posição alternativa acima antes de ocultar um rótulo não forçado.
- **Rótulos completos:** não forçados usam até 16 caracteres; selecionados/focados mantêm até 28 caracteres e largura até `min(200, viewport.width - 24)`. Todos os rótulos são limitados ao viewport do grafo, sem sobrepor o CTA `ENTRAR / START` em 360×640.
- **Nós reais ancorados:** cada nó continua recebendo `meshIndex` do ponto 3D mais próximo da nova malha e conectado por curva 3D; as chaves públicas existentes foram preservadas.

## Testes e verificação

- `~/flutter/bin/dart format lib/screens/start_graph_screen.dart test/start_graph_screen_test.dart`: aplicado.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 89.1s)`.
- `test/start_graph_screen_test.dart`: **14 testes verdes em 360×640**, incluindo:
  - micro-rótulos de estruturas/ambientes visíveis na escala padrão, sem overlaps com o CTA;
  - rotação vertical/horizontal mantendo largura/altura sem achatamento extremo;
  - zoom baixo ocultando rótulos, reset/zoom mantendo rótulos, foco com nome longo, orientação Y, piso de zoom/reset, mini-cartão, CTA e atalhos.
- Regressões em partes com `--concurrency=1`:
  - `test/world_hub_test.dart`: 2 verdes.
  - `test/build_mode_test.dart`: 16 verdes (executado em 4 grupos de 4 testes).
  - `test/walk_mode_test.dart`: 10 verdes.
  - `test/widget_test.dart`: 39 verdes (35 na primeira execução + 5 finais em grupo separado, com 1 repetição).
- Total verificado nesta rodada: **5 arquivos, 81 testes verdes**. A suíte completa em processo único não foi executada no Termux; em execuções longas de um único arquivo o runner do Flutter no ambiente às vezes encerra com `Bad state: Cannot close sink while adding stream` após alguns testes, sem falha de asserção; os lotes restantes foram reexecutados em grupos e passaram.

## O que não foi verificado

- **Aparelho físico:** não houve nova validação visual/tátil da malha cortical densa, das estrias do cerebelo, dos feixes radiais, do glow de contorno/sulcos, da nova faixa de pitch/reset e dos micro-rótulos em tela real.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push do C3.6d não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta rodada.
- Permanecem pendentes as validações visuais anteriores de S8.5–S10.2, Passo B, Passo C, C3.1–C3.6, C3.6a, C3.6b e C3.6c.
