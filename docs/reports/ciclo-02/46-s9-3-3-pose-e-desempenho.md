# Relatório 46 — S9.3.3: pose externa salva, culling e desempenho

**Data:** 2026-12-23
**Ciclo:** 02
**Marco:** S9.3.3 (fecha o S9.3)
**Estado:** concluído; CI do push não conferido (`gh` sem login); validação em aparelho físico pendente

## Diagnóstico da retomada

A sessão anterior foi interrompida antes de concluir documentação, commits e push. Na retomada:

- `git status -sb` / `git status --short`: `main` sincronizado com `origin/main`, sem commits locais à frente (`5ac3851` era o topo) e com alterações não commitadas apenas em `lib/geometry/draw_order.dart`, `lib/geometry/walk_world.dart`, `lib/screens/structure_screen.dart`, `lib/widgets/structure_3d_view.dart`, `test/draw_order_test.dart`, `test/walk_mode_test.dart` e `test/walk_world_test.dart`.
- `git log --oneline -8`: topo `5ac3851 S9.3.2.1: docs e relatorio`; histórico S9.3.2/S9.3.2.1 intacto.
- `git stash list`: vazio.
- `docs/reports/ciclo-02/`: último relatório era `45-s9-3-2-1-porta-por-dentro-e-refinos.md`; relatório 46 ainda não existia.

Classificação do escopo na retomada:

1. **Avaliação da persistência da pose:** parcial — o código já tinha `WalkPoseSession` em memória/sessão (sem schema/backup novos), faltando documentação e registro da decisão.
2. **Revisão de `cullBlocksByDistance`, `buildGroundGrid` e `orderStructurePrimitives`:** parcial — otimizações já aplicadas no código, faltando documentação.
3. **Testes focados em geometria e modo Andar:** feito no código/testes e verde em execuções anteriores; faltava repetir a verificação final junto do `git diff --check`/análise.
4. **Documentação e relatório 46:** não feito — concluído nesta retomada.

## Objetivo

Salvar a pose externa do modo Andar sem alterar schema/backup, revisar culling, grade e ordem de desenho para reduzir alocações/custo em cenas maiores preservando o comportamento da S9.3.1–S9.3.2.1, adicionar testes focados e atualizar a documentação.

## Decisões

- **Sem SQLite v15/backup v11:** persistir a pose em banco exigiria aprovação Nível 2. Como o escopo aceita estado em memória/sessão, `WalkPoseSession` guarda a pose em um mapa estático durante a sessão do app; ela não sobrevive ao encerramento do processo. O schema permanece **v14** e o backup permanece **v10**.
- **Chave por estrutura e criação:** `structureId` + `createdAt` evita que uma estrutura recriada com o mesmo id herde a pose de outra; também isola os testes em banco em memória.
- **Pose salva em todos os movimentos:** abre a estrutura restaurando a pose salva (ou a inicial), e grava em Passo ◀/▶, arraste de câmera, Reposicionar, entrada pela porta (`outsidePose`) e retorno da sala (`outsidePose`). O retorno da porta mantém o comportamento do S9.3.2 e os testes existentes.
- **Otimizações sem mudar regras:** culling mantém pegada rotacionada, ordem, limite inclusivo de 300 m e descarte de distância negativa/NaN; grade mantém alinhamento global, raio 60 m, teto 600, passo adaptado e linhas fortes a cada 10 m; ordem de desenho mantém culling frontal, exclusão de piso, profundidade e desempate de blocos apoiados.

## Implementação

- `lib/geometry/walk_world.dart`: `WalkPoseSession` (`read`/`save`/`clear`); `cullBlocksByDistance` calcula a pegada XZ rotacionada direto dos quatro cantos sem `boundsForBlocks([block])`, compara distância ao quadrado e evita `sqrt`; `buildGroundGrid` calcula antecipadamente as quantidades de linhas verticais/horizontais respeitando stride e teto e usa índices-base para as linhas fortes sem divisão por linha.
- `lib/geometry/draw_order.dart`: `orderStructurePrimitives` calcula a profundidade pelo centro da face/triângulo (mesma projeção linear), obtém centro/normal uma vez por item, elimina as listas temporárias de cantos/vértices de profundidade e cacheia as pegadas XZ por identidade somente quando há empate de profundidade para o desempate `_restsOn`.
- `lib/screens/structure_screen.dart`: campo `_structureCreatedAt`, leitura da pose salva em `_prepare`, gravação em `_resetWalk`, `_stepWalk`, `_setCameraMode`, `_enterDoor`/retorno e `onWalkPoseChanged`.
- `lib/widgets/structure_3d_view.dart`: fade das linhas da grade troca `math.pow` por multiplicação e reutiliza um único `Paint` no laço.
- Testes: `test/walk_world_test.dart` ganha casos de culling rotacionado/negativo/limite/ordem, sessão por estrutura/criação e parâmetros inválidos de grade; `test/draw_order_test.dart` ganha ordenação longe→perto sem piso; `test/walk_mode_test.dart` limpa a sessão no `setUp` e adiciona teste de pose restaurada ao reabrir a estrutura e Reposicionar.

## Diagnóstico de falhas no desenvolvimento

- Erros iniciais de compilação no teste novo (`identical` usado como matcher) e duas expectativas numéricas incorretas no teste de grade/culling foram corrigidos nos próprios testes; nenhuma lógica de produção precisou ser revertida ou alterada após as falhas. As execuções seguintes ficaram verdes.

## Testes e validação

- **Análise estática:** `flutter analyze --no-pub` final `No issues found! (ran in 76.2s)`.
- **`git diff --check`:** limpo.
- **Testes em partes (Termux, `--concurrency=1`):**
  - geometria/andar puro: `walk_world_test.dart` 11, `draw_order_test.dart` 2, `outer_faces_test.dart` 4, `shape_meshes_test.dart` 8, `orbit_camera_test.dart` 5 — `+30: All tests passed!`
  - modo Andar: `walk_mode_test.dart` — `+7: All tests passed!` (inclui o novo caso de pose salva ao reabrir)
  - porta/S9.3.2.1: `door_flow_test.dart` 14 + `door_portal_test.dart` 13 — `+27: All tests passed!`
- Nenhuma migração, backup ou importação foi alterada; os testes de schema/backup existentes não foram executados nesta rodada (fora da área alterada) e permanecem como cobertura anterior do v14/v10.

## Documentos

- `ARCHITECTURE.md`: nova seção S9.3.3 com decisão de sessão sem banco, `WalkPoseSession`, otimizações e limites; referências de `walk_world.dart`, `draw_order.dart`, `structure_3d_view.dart` e `structure_screen.dart` atualizadas.
- `PROJECT_STATUS.md`: S9.3.3 e S9.3 marcados como entregues, próximo S9.4, resultados de testes e pendência de validação/desempenho real.
- `HANDOFF.md`: estado, próximos passos (S9.4) e reports 32–46 atualizados.
- `ROADMAP.md`: S9.3.3 e S9.3 marcados como feitos, cronograma S9.4 → prefabs → Passo B → Passo C mantido.
- `docs/IDEIAS.md`: nota da entrega da pendência técnica do S9.3.3 e do limite de persistência em banco.
- Este relatório 46.

## Não verificado / limites

- Validação em aparelho físico: restauração da pose ao reabrir a estrutura, sensação de Reposicionar salvo e ganho real de desempenho com muitos blocos não foram medidos; o desempenho com cenas grandes continua sem medição quantitativa.
- A pose salva se perde ao encerrar o processo do app (decisão explícita para não alterar schema/backup).
- CI do push: **não conferido** (`gh` sem login).
- S9.4 (gavetas inferiores e carrossel de salas) não foi iniciado; cronograma maior preservado.
