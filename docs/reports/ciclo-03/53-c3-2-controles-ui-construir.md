# Relatório 53 — C3.2: Controles PS1/PS2 no Explorar + UI de Construção mobile (sem alterar schema)

**Data:** 2026-12-28
**Ciclo:** 03
**Marco:** C3.2
**Estado:** concluído (schema SQLite v17 e backup `.zip` v13 preservados)

## Fase 0 — Diagnóstico da retomada

Saída literal dos comandos executados antes de qualquer edição:

- `git status -sb`:
  ```
  ## main...origin/main
   M lib/geometry/walk_world.dart
   M lib/screens/structure_screen.dart
   M test/build_mode_test.dart
   M test/walk_mode_test.dart
   M test/walk_world_test.dart
  ```
- `git status --short`:
  ```
   M lib/geometry/walk_world.dart
   M lib/screens/structure_screen.dart
   M test/build_mode_test.dart
   M test/walk_mode_test.dart
   M test/walk_world_test.dart
  ```
- `git log --oneline -8`:
  ```
  7de2559 C3.1: ergonomia do modo construir
  466c26a Passo C: docs e relatorio 51
  99de949 Passo C: notas, busca, mapa em grafo e percursos
  54ee1f7 Passo B: docs, relatorio 50 e formatacao
  9cac336 Passo B: hub com mundos, pastas, filtros e favoritos
  ad69684 Passo B: schema v16, backup v12 e modelos de mundos/pastas
  014db0c S10.2: testes, docs e relatorio 49
  ea60f8f S10.2: UI de vinculo e navegacao para estrutura aninhada
  ```
- `git stash list`: vazio (sem saída).
- `ls docs/reports/ciclo-03/`:
  ```
  52-c3-1-ergonomia-construir.md
  ```

Não havia commits locais `ahead`; o trabalho interrompido estava como WIP não commitado nos cinco arquivos acima. O relatório 53 não existia e a documentação de estado ainda estava em C3.1.

### Classificação dos itens do C3.2 antes da retomada

1. **Controles estilo emulador PS1/PS2 no Explorar — parcial.** O WIP já trazia `_StructureWalkBar` com botões de 44 dp, giro/strafe em `WalkWorld`, `_WalkPadButton` com repetição por `Timer` cancelado no `dispose`, testes de gamepad em `walk_mode_test.dart` e layout 360×640. Faltavam: toggle de sensibilidade em memória (não existia no estado nem em `Structure3DView`), reorganização do D-pad para frente/trás/strafe no canto inferior esquerdo com giro/ações no cluster direito, e teste explícito de repetição sem timer pendente.
2. **UI de Construção estilo jogos mobile — parcial.** O WIP já tinha ações da gaveta por ícone (`Adicionar`, `Prefab`, `Editar`, `Remover`), cartão do bloco com ellipsis, botões de passo fino ±0,1 m e tooltips de 15°, além de manter grade em memória restrita a passo/arrasto direto e encaixe por face em 0,5 m. Faltavam as ações rápidas `Mover` (ícone/semântica no move pad), `Girar` (ícone com giro rápido e desfazer) e `Tamanho` (ícone do formulário), além de compactar textos/seções do formulário e cobrir isso nos testes.
3. **Chaves públicas e compatibilidade — parcial.** As chaves públicas existentes estavam preservadas no WIP e nenhum arquivo de schema/backup foi tocado, mas os fluxos de regressão (Passo B/C, S10.2, backup v13 e telas) ainda não tinham sido executados nesta retomada.
4. **Testes e documentação — parcial.** `walk_mode_test.dart`, `walk_world_test.dart` e `build_mode_test.dart` já tinham expansões WIP, mas `ARCHITECTURE.md`, `PROJECT_STATUS.md`, `HANDOFF.md`, `ROADMAP.md` e o relatório 53 ainda não tinham sido atualizados para C3.2.

## Finalização realizada nesta retomada

- **Controles de Andar/Explorar:**
  - `_StructureWalkBar` (142 dp) reorganizada: D-pad compacto no canto inferior esquerdo com `structure_walk_step_forward`, `structure_walk_step_back`, `structure_walk_strafe_left` e `structure_walk_strafe_right`; centro com `structure_walk_sensitivity` (44 dp) alternando sensibilidade normal/alta em memória (`_walkHighSensitivity`, fator 1,75); cluster direito com `structure_walk_turn_left`, `structure_walk_turn_right`, `structure_walk_reset` e `structure_walk_face_forward` (todos 44 dp).
  - `Structure3DView` recebe `walkLookSensitivity` (padrão 1,0) para o arraste de câmera na área principal; `WalkWorld` ganhou `stepStrafe`/`turn` e constantes `walkLookYawSpeed`, `walkLookPitchSpeed`, `walkHighSensitivityFactor`; a pose continua salva em `WalkPoseSession` (sem banco).
  - Teste de repetição ao segurar valida múltiplos passos e desmontagem sem `Timer` pendente.
- **UI de Construção mobile:**
  - Adicionada ação rápida `drawer_rotate_selected_button` (`Girar`, +15° com checagem de sobreposição, desfazer/refazer e recarga), mantendo `drawer_edit_selected_button` como `Tamanho`, `drawer_prefab_button` (`Prefab`) e `drawer_add_button` como ícones de 44 dp; `move_pad` ganhou ícone/semântica `Mover` mantendo o texto `[Mover X m]`; `build_grid_button` (`Grade`) e `build_direct_drag_toggle` (`Arrastar`) mantidos com 44 dp.
  - Formulário de forma mantém as seções/chaves (`Identidade`, `Tamanho (m) e giro`, `Aparência`, posição), atalhos ±0,5 m e ±15° existentes, botões finos ±0,1 m por dimensão (44 dp), tooltips de passo e textos/seções encurtados; encaixe por face segue em 0,5 m e grade em memória (0,25/0,5/1,0 m) continua restrita a passo e arrasto direto.
- **Compatibilidade:** nenhuma chave pública listada foi removida ou renomeada (`build_grid_button`, `build_direct_drag_toggle`, `structure_measure_ruler`, `structure_reset_camera`, `map_fit_button`, `map_scene_node_*`, `map_structure_node_*`, `hub_notes_button`, `hub_search_button`, `hub_routes_button`). Nenhuma alteração em schema SQLite (v17) ou backup (v13), nem em banco/importação.
- **Documentação:** atualizados `ARCHITECTURE.md`, `PROJECT_STATUS.md`, `HANDOFF.md`, `ROADMAP.md` e criado este relatório.

## Verificação

- `git diff --check`: limpo.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 69.8s)`.
- Testes em partes com `~/flutter/bin/flutter test --no-pub --concurrency=1` (suíte completa não foi executada em processo único, conforme orientação para Termux):
  - `test/walk_mode_test.dart`: 10 verdes (gamepad PS, sensibilidade em memória, repetição sem timer pendente, 360×640 sem overflow; `tester.takeException()` nulo).
  - `test/build_mode_test.dart`: 19 verdes (ações por ícone em 44 dp, Girar/Tamanho, passos ±0,1 m/±15° salvos, grade/passo, face snap inalterado com grade 1 m, régua/deslocamento, arrasto direto com snap/desfazer/refazer/Enquadrar, sobreposição e 360×640).
  - `test/walk_world_test.dart`: 12 verdes (inclui `stepStrafe`/`turn`, colisão, culling e sessão).
  - `test/block_placement_test.dart`: 4 verdes.
  - `test/block_snap_test.dart`: 10 verdes.
  - `test/nested_structure_test.dart`: 2 verdes.
  - `test/prefabs_test.dart`: 6 verdes.
  - `test/notes_routes_ui_test.dart`: 4 verdes.
  - `test/door_flow_test.dart`: 14 verdes.
  - `test/widget_test.dart`: 41 verdes.
- Schema/backup/migração não foram alterados em código nem executados nesta rodada (apenas testes de UI/geometria/regressão acima).

## O que não foi verificado

- **Aparelho físico:** validação visual e de toque real do D-pad/gamepad no modo Andar (tamanho dos alvos, encaixe em 360×640 real, sensação da sensibilidade normal/alta, repetição ao segurar sem timer pendente, arraste para olhar), das ações rápidas `Mover`/`Girar`/`Tamanho`/`Grade`/`Arrastar`/`Prefab`, do formulário compacto e dos atalhos ±0,1 m/±0,5 m/±15° em tela real não foi realizada. A validação visual pendente de S8.5–S10.2, Passo B, Passo C e C3.1 também continua pendente.
- **CI:** não conferido (`gh auth status` informou que não há login em nenhum host GitHub); o workflow do push do C3.2 não foi acompanhado.
