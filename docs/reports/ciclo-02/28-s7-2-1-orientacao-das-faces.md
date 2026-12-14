# 28 — S7.2.1: orientação das imagens nas faces vestidas

- **Data/Hora (UTC):** 2026-12-13
- **Branch/HEAD de partida:** main @ b42244d (working tree limpo)
- **Escopo:** corrigir o mapeamento UV das seis faces vestidas para a imagem nunca aparecer espelhada nem girada, mantendo o cover centralizado. Sem schema, backup ou dependência novos.

## Diagnóstico

O teste de orientação projeta os quatro cantos do recorte visível da imagem com a mesma câmera/projeção do `RoomScreen`: paredes vistas de frente; chão de pé na entrada olhando para o fundo e para baixo; teto de pé na entrada olhando para o fundo e para cima.

Antes da correção, **todas as seis faces falharam apenas em v**:

- `piece_wall_front` — v invertido.
- `piece_wall_right` — v invertido.
- `piece_wall_back` — v invertido.
- `piece_wall_left` — v invertido.
- `piece_floor` — v invertido.
- `piece_ceiling` — v invertido.

Em todas, u já crescia para a direita da tela e a linha de topo/base permanecia horizontal. Não houve troca de eixos nem espelhamento horizontal no mapeamento. A impressão de giro de 90° nas laterais não se confirmou; o padrão em losangos e o corte do cover em faces com proporções diferentes podem explicar a leitura visual.

Primeira falha exata (após corrigir um erro do helper de teste, que aplicava translação a vetores de direção):

```
piece_wall_front mantém topo, base e esquerda na tela [E]
  Expected: a value less than <25.0>
    Actual: <587.5>
     Which: is not a value less than <25.0>
  v invertido
```

## Causa

O mapeamento antigo usava `uvTop + v * uvH`. Para as seis faces do molde, o topo da imagem precisa estar no parâmetro local `v = 1`:

- paredes: v cresce do chão para o teto;
- chão: v cresce da entrada para o fundo, e o topo da imagem fica no fundo;
- teto: v cresce do fundo para a entrada, e o topo da imagem fica na entrada.

Como o topo da imagem estava em `v = 0`, toda face aparecia de cabeça para baixo. O eixo u já estava correto nas seis.

## Correção

- Novo `FaceUvMapping` em `lib/geometry/face_texture.dart`, com defaults identidade para os testes puros de UV.
- `roomFaceUvMapping = FaceUvMapping(flipV: true)` aplicado em `vertexUvPixels` no `RoomScreen`.
- `ImageUvRect.cover` não mudou: o recorte continua centralizado e a proporção preservada.
- Nada de projeção, câmera, colisão, raycast, planta, colunas, portais, schema ou backup foi alterado.

## Qualidade de textura

`FilterQuality.medium` está no `ui.ImageShader`, que é o filtro usado por `drawVertices`; o `Paint` não é o lugar certo. Uma sonda descartável com imagem 2×2 confirmou que a coordenada `(0,0)` da textura é o topo da imagem no `drawVertices`.

O granulado em paredes muito próximas pode continuar: a imagem é decodificada em resolução cheia e o shader não usa mipmaps. Melhorar isso exigiria redução controlada ou geração de mipmaps, com risco de perda de detalhe; não foi feito neste passo.

## Testes

- `widget_test` + `walk_mode_test` + `portal_environment_test`: **24**.
- `ground_plane_test` + `perspective_guides_test` + `viewer_ground_test`: **25**.
- `room_screen_test` + `face_texture_test` + novo `face_orientation_test`: **35** (18 + 11 + 6).
- `database_test` + `database_migration_test` + `database_v7_test` + `database_v8_migration_test` + `import_service_test` + `backup_service_test`: **44**.
- Total: **128** testes passando, executados em partes.

`flutter analyze --no-pub`: **No issues found!**

## Comandos principais

```bash
~/flutter/bin/flutter test --no-pub test/face_orientation_test.dart
~/flutter/bin/flutter test --no-pub test/face_texture_test.dart
~/flutter/bin/flutter test --no-pub test/room_screen_test.dart
~/flutter/bin/flutter analyze --no-pub
```

## Arquivos alterados

- `lib/geometry/face_texture.dart`
- `lib/screens/room_screen.dart`
- `test/face_orientation_test.dart` (novo)
- `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md`, este relatório

## Fora de escopo / próximo

- Sem schema ou backup novos.
- Próximo: **S7.3** — colunas e peças volumétricas como slots, com sombra e escala por profundidade.
- Depois: **Passo B** (mundos e pastas, schema v10) e **Passo C** (links, busca, grafo e percurso numerado).
