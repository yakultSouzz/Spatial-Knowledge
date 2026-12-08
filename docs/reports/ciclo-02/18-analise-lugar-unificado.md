# 18 — Análise: Lugar unificado (foto + ambiente)

- **Data/Hora (UTC):** 2026-12-08 15:53 UTC
- **Branch/HEAD de partida:** main @ 57f4dde
- **Escopo:** somente análise de código e proposta. Nenhuma alteração de código, teste, schema, dependência, workflow ou build. Único arquivo deste passo: este relatório.
- **Pergunta central:** como transformar "cena com foto" e "ambiente construído" em um único conceito de **Lugar**, começando pela foto como base com chão (Etapa 1) e depois vestindo a foto sobre o molde (Etapa 2), removendo o giroscópio/3D.

## Resumo executivo

O banco já é praticamente unificado: `scenes` guarda tanto fotos quanto ambientes (coluna `type` e medidas nulas/opcionais), e o hub já lista os dois com o mesmo cartão. A diferença real está na **camada de conteúdo**: foto usa `hotspots` (coordenadas normalizadas 2D) e ambiente usa `scene_parts` (coordenadas métricas 3D + `memory_id`). As guias de perspectiva existem, mas os pontos de fuga **vivem só em memória** e não são persistidos. Recomendo manter uma única tabela `scenes` como **Lugar** e evoluir o schema para **v7 aditivo** (guias + plano de chão), deixando `scene_parts.image_path` (já existente e não usado) para os recortes da Etapa 2. O backup sobe para **v3** (exporta; importa v1, v2 e v3).

---

## P1. Onde ficam objetos, memórias, portais e posições hoje

**Lugar com foto** (`type='image'`):
- A base é uma linha em `scenes` (`id`, `name`, `image_path`, `created_at`; `width/depth/height` nulos).
- Objetos/nós são linhas em `hotspots` (`lib/database/database_helper.dart:138`): `scene_id`, `x_coord`/`y_coord` **normalizados 0..1**, `type` (`memory`/`formation`/`orientation`/`portal`/`island` no seed), `label`, `targetSceneId`, `customIconPath`, `scale`, `rotation`, `zIndex`.
- A memória em si fica em `memories` (`title`, `content_markdown`, datas) e é ligada ao hotspot por `associations` (`hotspot_id`, `memory_id`, `relation_type`).
- Portal é um hotspot com `targetSceneId` apontando para outro Lugar; o dropdown do construtor filtra `scene.type != 'environment'`, ou seja, ambiente não recebe portal.
- Posição do objeto é a coordenada normalizada sobre a imagem (`0.30/0.40` no seed, `database_helper.dart:290`).

**Lugar construído** (`type='environment'`):
- Linha em `scenes` com `width/depth/height` preenchidos (default `3 × 3 × 2,7`).
- Peças em `scene_parts` (`database_helper.dart:173`): `part_type` (`piece_wall_front`, `piece_wall_right`, `piece_wall_back`, `piece_wall_left`, `piece_floor`, `piece_ceiling`, `column`), `x/y/z`, `width/height/depth`, `rotation`, `color` ARGB, `image_path` **nullable e hoje sempre nulo**, `memory_id` (1:1), `z_order`.
- Ser uma coluna com memória ou uma peça (`piece_*`) com memória é o que guarda o vínculo espacial da memória (`room_screen.dart:199-214`, `686-711`).
- Posição do observador (`_cam: x,z,yaw`) **não é persistida**; a cada abertura começa em `_freeStart` (`room_screen.dart:227`, `305-316`).

**O que o modo construtor e o "giroscópio" fazem:**
- `SceneViewer` tem `isBuilderMode` (`_guidesMode`) e, no modo construtor, adiciona/arrasta hotspots sobre a foto via `PerspectiveGuidesOverlay` (pontos de fuga ajustáveis por arraste).
- O "giroscópio" é, na prática, o **acelerômetro** (`sensors_plus`): `_startParallaxListener`/`_stopParallaxListener`, `_tiltX/_tiltY`, getter `_parallaxOffset` e botão `parallax_toggle_button` deslocam a imagem para dar paralaxe de movimento. Não é giroscópio real e não altera posições persistidas.

## P2. Onde ficam VPs/horizonte e se persistem

- `lib/widgets/perspective_guides_overlay.dart`: `_vps` é `List<Offset>` normalizada, **apenas em memória** (comentário "Vivem apenas em memória (D6 do Ciclo 02)").
- Defaults por modo (`_defaultVpsFor`): modo 1 = `(0.5, 0.5)`; modo 2 = `(0.15, 0.5)` e `(0.85, 0.5)`; modo 3 = `(0.15, 0.2)`, `(0.85, 0.2)` e `(0.5, 0.95)`. Nos modos 2/3 os dois VPs do horizonte compartilham a mesma altura; o horizonte é a média dos `dy`.
- Não há callback para o pai nem coluna no banco. Fechar a tela perde os ajustes. Esse é o principal bloqueio técnico da Etapa 1.

## P3. Como o RoomScreen guarda peças/memórias/posição e o que reutilizar

- `_load` (`room_screen.dart:179-230`): carrega `scene`, `getScenePartsForScene`, reconstrói `_columns` e `_pieceMemories` (mapa nome da peça → `memory_id`); medidas vêm de `scene.width/depth/height` (fallback 3/3/2,7).
- `_columns` são `ScenePart` do tipo `column`, com `scenePartId` persistido, `localId` de UI, `x/z`, `memoryId`; peças fixas (`piece_*`) só existem como linhas quando têm memória (`width/height/depth = 0`).
- Câmera é `_Camera(x, z, yaw)` em memória; movimento `_move` (avança/recua/lateral), colisão com colunas, limite nas paredes.
- Toque `_tap` faz raycast contra os 6 planos e as colunas (slab), exige distância ≤ `_reach = 1.8 m` e abre o diálogo de memória (`room_screen.dart:459-527`).
- Modo planta (`_plan`) cria/arrasta colunas com snap de 0,25 m e remove coluna+memória.
- Diálogo de medidas (`_DimsDialog`) e `updateSceneDimensions` persistem as dimensões; colunas são reposicionadas para dentro do novo limite.
- **Reutilizável na Etapa 1:** projeção perspectiva (`_focal`, `_project`), raycast contra plano, regra de proximidade, padrão de persistência via `scene_parts`/`updateScenePart`, e o diálogo de medidas. **Não reutilizável:** a geometria de sala fechada com 6 planos como base da foto.

## P4. Tabela comum vs. diferente

- `scenes` já é a tabela comum do Lugar: um lugar por linha, `type` indica a base. O hub e o mapa consomem `getAllScenes` e não precisam de mudança.
- O que **pode** continuar separado por camada:
  - foto: `hotspots` + `associations` (2D normalizado, portal);
  - construído: `scene_parts` (métrico 3D, peças e colunas).
- Recomendação: **não fundir `hotspots` e `scene_parts` agora**. São espaços de coordenadas diferentes (imagem vs. metros) e fundir exigiria migração destrutiva sem ganho imediato. Unificar o **conceito** (Lugar) e a UI; manter as duas camadas de conteúdo e convergir depois, se necessário.

## P5. Modelo unificado + schema + backup

**Modelo:** `Lugar = scenes` com `type` (`image` | `environment`) reinterpretado como "base do Lugar"; `width/depth/height` opcionais; guias de perspectiva/fundo; conteúdo em `hotspots` (foto) e/ou `scene_parts` (molde). Medidas continuam sendo a verdade métrica do molde.

**Schema recomendado — v7 aditivo (sem recriar tabelas):**
- Em `scenes`: `vp_mode INTEGER DEFAULT 0`, `vp1_x REAL`, `vp1_y REAL`, `vp2_x REAL`, `vp2_y REAL`, `vp3_x REAL`, `vp3_y REAL`, `horizon_y REAL`, `floor_y REAL` (opcional). Nulos = usar defaults.
- Motivo de colunas em `scenes` e não em tabela nova: são 1:1 com o Lugar e evitam join/CRUD extra; backup e CRUD existentes já leem `scenes` inteiro.
- **Etapa 2 não precisa de schema novo:** `scene_parts.image_path` já existe e está sempre nulo; passa a guardar o recorte da foto por peça. `z_order` já existe para ordem de desenho.
- Não recomendo v8 para esta fase. Se `scene_parts.image_path` se mostrar insuficiente (ex.: precisar de retângulo de origem no recorte), aí sim uma v8 com colunas de crop.

**Backup:**
- `exportDatabaseToJson` (`database_helper.dart:625`) exporta `version: 2` e já inclui `sceneParts`; como consulta `scenes` inteira, as colunas novas sairiam automaticamente.
- `ImportService.parse` aceita só `version == 1 || 2` e valida colunas por allowlist (`_sceneColumns`, `import_service.dart:75-85`). **Sem ajuste, o próprio backup v3 seria rejeitado.**
- Recomendação: exportar **v3** (com colunas de guias), importar **v1/v2/v3**; adicionar as novas colunas em `_sceneColumns`; deixar campos ausentes = defaults. Migração local v6→v7 é `ALTER TABLE ... ADD COLUMN` (não destrutiva); lugares existentes ficam com guias nulas e passam a usar os defaults.

## P6. Etapa 1 — foto como base com chão

Objetivo: andar sobre a foto como se o chão fosse um plano, sem 3D real.

1. **Persistir guias:** mover `_vps`/horizonte do overlay para o Lugar (colunas v7), com load/save no `SceneViewer`; expor callback para o pai (ou ler direto do banco).
2. **Derivar o plano do chão:** usar horizonte + VPs para obter a reta do chão; mapear toque na imagem para um ponto no plano (homografia/projeção inversa simplificada). Sem VP explícito, assumir `horizon_y` default (ex.: 0,55) e um único VP central.
3. **Posicionar objetos/memórias no chão:** o hotspot ganha uma posição de mundo (`x,z`) derivada do chão; `x_coord/y_coord` continuam guardando a posição na imagem para desenho. Escala do ícone/marcador proporcional à distância (mais longe = menor).
4. **Andar:** arrastar para frente/trás projeta um deslocamento no plano em direção ao VP; a foto sofre zoom leve + deslocamento limitado (não atravessa o horizonte). Andar lateral permanece limitado; giro de visão limitado (não 360°).
5. **Interação:** manter toque → memória com regra de proximidade; portais continuam hotspots com `targetSceneId`; modo planta não se aplica à foto (ele é do molde).
6. **Proximidade e alcance:** alcance em metros derivado da escala do chão; sem escala calibrada, usar alcance fixo em "unidades de chão" e calibrar com um objeto de referência depois.

## P7. Etapa 2 — foto vestindo o molde

Objetivo: a foto vira textura de um molde construído (parede/céu/fundo), sem 3D real.

1. Manter o `RoomScreen` como editor do molde (peças, colunas, medidas, memórias).
2. No Lugar construído com foto, desenhar cada peça com `image_path` (recorte) em vez da cor pastel; sem recorte, mantém a cor pastel como molde vazio.
3. Construtor de recorte: retângulo da foto → face (parede/chão/teto), gravado em `scene_parts.image_path`; `z_order` decide sobreposição.
4. Ordenação/oclusão: continuar desenhando peças e colunas por distância; recortes seguem a mesma ordem.
5. Memórias: mesma ligação `scene_parts.memory_id` já existente; não mudar interação.

## P8. Remoção do giroscópio/3D

- **Giroscópio/paralaxe:** remover `_accelerometerSubscription`, `_startParallaxListener`/`_stopParallaxListener`, `_tiltX/_tiltY` e o botão `parallax_toggle_button` do `SceneViewer`; remover o uso de `sensors_plus` se não sobrar outro consumidor. A foto fica estável.
- **"3D":** não introduzir engine 3D; a Etapa 1 é projeção sobre plano e a Etapa 2 é foto mapeada em faces. O `RoomScreen` atual continua sendo um molde 2.5D em primeira pessoa (não é o 3D a remover); o que sai é a promessa de navegação 3D na foto e o sensor.
- **Cuidado:** remover o sensor exige teste em aparelho (abrir/fechar cena, girar o telefone) para garantir que nenhum listener ficou órfão e que o layout não depende de tilt.

## P9. Tema isekai no RoomScreen (cores pastel)

- Cores das peças estão fixas em `_buildPieces` (`room_screen.dart:75-86`): `0xFF9DB4A8` (frente), `0xFFC4A08C` (direita), `0xFFA5A1BC` (trás), `0xFFCDBB8C` (esquerda), `0xFF8F6A4C` (chão), `0xFFD9D5CA` (teto).
- Colunas usam `0xFFB9C4CC`/`0xFF96A3AD` (`_faces`, `1037-38`); planta usa `0xFFD9D5CA`, `0xFFA9A49A`, `0xFF4A3528`, `0xFF5D6D79`, seleção `0xFFFFC107`, observador `0xFFC4412F` (`_PlanPainter`, `1103-1140`).
- **É seguro trocar** por constantes de `IsekaiColors`/tema, mantendo a variação claro/escuro por face (essencial para ler a geometria) e o contraste do texto sobre o fundo. Riscos baixos: perda de distinção entre faces se todas virarem o mesmo tom; contraste do hint e dos botões. Diálogos já herdam o tema (sem fundo cinza fixo), então não precisam de mudança.
- Recomendação: mapear cada cor atual para um tom equivalente da paleta isekai (azul-noite/dourado/pastéis dessaturados) em vez de usar só duas cores.

## P10. Divisão em passos pequenos

| Passo | Escopo | Risco | Testar no aparelho | Migração |
|---|---|---|---|---|
| S1 | Remover paralaxe/`sensors_plus` do `SceneViewer` e o botão de toggle | Baixo | abrir/fechar cena, girar aparelho, construtor | não |
| S2 | v7: colunas de guias em `scenes` + persistir VPs/horizonte no overlay/viewer | Médio | ajustar VPs, fechar e reabrir | **sim (v6→v7 aditiva)** |
| S3 | Backup v3 (exportar + importar v1/v2/v3 e aceitar colunas novas) | Médio | exportar, reimportar, abrir lugares antigos | não (formato) |
| S4 | Etapa 1a: derivar plano do chão e posicionar marcador no chão por toque | Médio-alto | tocar chão perto/longe, escala, precisão | não |
| S5 | Etapa 1b: andar para frente/trás na direção do VP com zoom limitado | Médio | atravessar a cena, limite do horizonte, portais | não |
| S6 | Tema isekai no `RoomScreen` (peças, colunas, planta) | Baixo | legibilidade das faces e do hint | não |
| S7 | Etapa 2: recorte da foto por peça em `scene_parts.image_path` | Alto | mapear recorte, ordem/oclusão, memória por peça | não |

Ordem sugerida: S1 → S2 → S3 → S6 (baratos e destravam o resto) → S4 → S5 → S7. Marcar S2 como a única migração de banco desta fase; S3 é mudança de formato de backup.

## P11. Riscos, dúvidas e recomendação

**Riscos técnicos**
- Foto sem horizonte/VP claro (foto aérea, close) quebra a derivação do chão → precisa fallback manual (arrastar horizonte/VP) e defaults.
- Persistir VPs normalizados não basta se a imagem for recortada/redimensionada; manter sempre em coordenadas normalizadas da imagem original resolve.
- Backup v3 sem atualizar `_sceneColumns` rejeitaria o próprio arquivo exportado; e importar v2 em app v7 precisa preencher guias com default.
- Andar sobre foto sem calibração métrica gera escala inconsistente entre lugares; aceitar "unidade de chão" por lugar e calibrar depois.
- Etapa 2 (recorte por face) é a de maior esforço: mapeamento retângulo→face e oclusão são fáceis de ficar visualmente errados.

**Perguntas curtas**
1. Um Lugar tem só **um plano de chão** ou pode ter níveis/andares?
2. Ambiente construído continua existindo **sem foto** (molde vazio), ou todo Lugar passa a exigir foto?
3. Portais devem existir **da foto para o molde** e vice-versa, ou só entre lugares de foto nesta fase?
4. A posição do observador (`_cam`) deve ser **persistida** por Lugar ou sempre reiniciar?
5. Backup: pode **exportar só v3** (import continua aceitando 1/2) ou precisa exportar v2 para compatibilidade com builds antigos?

**Recomendação:** começar por S1+S2+S3 (remover sensor, persistir guias, backup v3), que são pequenos e independem da geometria nova; depois S4/S5 para provar a Etapa 1 em uma foto real; só então S7. Manter `hotspots` e `scene_parts` separados nesta fase.

## Arquivos consultados

- `lib/database/database_helper.dart` (schema v6, CRUD, `deleteScene`, `updateSceneDimensions`, `replaceAllData`, export v2)
- `lib/services/import_service.dart` (allowlists, versões 1/2, validação de FKs, placeholder)
- `lib/screens/room_screen.dart` (molde, câmera, raycast, planta, memórias, cores)
- `lib/screens/scene_viewer.dart` (paralaxe/acelerômetro, builder, hotspots, portais)
- `lib/widgets/perspective_guides_overlay.dart` (VPs em memória, defaults, horizonte)
- `lib/screens/scene_list_screen.dart` (hub unificado, roteamento foto/ambiente)
- `lib/models/scene.dart`, `hotspot.dart`, `scene_part.dart`, `memory.dart`, `association.dart`
- `docs/reports/ciclo-02/17-tema-isekai-hub.md` (formato e estado anterior)
