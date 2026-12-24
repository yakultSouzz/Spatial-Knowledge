# Relatório 48 — S10.1: prefabs em código e análise de aninhamento

**Data:** 2026-12-24
**Ciclo:** 02
**Marco:** S10.1
**Estado:** prefabs entregues; aninhamento estrutura/planeta/portal **bloqueado por exigir schema v15/backup v11** e aguardando aprovação Nível 2; CI do push não conferido (`gh` sem login); validação em aparelho físico do S10.1 pendente

## Diagnóstico da retomada

- Base no início da sessão: `main` em `55e5b08` (`S9.4: testes, docs e relatorio 47`), árvore limpa, schema **v14** e backup **v10**.
- Contexto informado no início do S10.1: S9.4 publicada em `origin/main`, CI verde e validada em aparelho físico. Essa validação externa não foi reverificada nesta sessão.
- Cronograma mantido: `prefabs → Passo B → Passo C`. Passo B e Passo C não foram iniciados.

## Objetivo

Entregar um catálogo puro de prefabs compostos por blocos comuns de `structure_blocks`, expor a inserção compacta na gaveta de construção sem aumentar sua altura nem quebrar 360×640, e analisar se o aninhamento de estrutura dentro de estrutura/planeta/portal pode ser feito sem schema novo. Se exigisse SQLite v15/backup v11, a parte de aninhamento deveria parar antes de qualquer alteração de banco.

## Fase 0 — Levantamento

- **`StructureBlock`:** campos atuais `shape`, `label`, `posX/posY/posZ`, `rotY`, `sizeW/sizeD/sizeH`, `sortOrder`, `imagePath`, `color`, `sceneId` e `doorFace`. As formas disponíveis são `box`, `cylinder`, `cone`, `sphere` e `plane`; todas as peças de prefab usam apenas essas formas e são inseridas como blocos decorativos comuns (`sceneId` nulo).
- **Inserção em lote:** `DatabaseHelper` não tinha operação em lote; foi adicionado `insertStructureBlocks(List<StructureBlock>)` em transação, sem mudança de tabela, coluna ou versão de schema.
- **Aninhamento:** não existe vínculo persistente de bloco para outra estrutura. `sceneId` aponta para ambiente/cena e `doorFace` só descreve a face da porta interna; `structures.kind` já distingue `building/city/planet/other`, mas não liga um bloco de uma estrutura a outra estrutura. Portanto, navegar para estrutura/planeta/portal aninhado com retorno seguro e persistente **exige schema v15/backup v11**; nenhuma alteração de banco foi feita.
- **Revisão inline (checagem somente leitura):** `RoomScreen._reviewMemory` grava a memória atualizada no banco, atualiza o estado e retorna o objeto; `_ObjectMemoryCardState._submitReview` aguarda esse retorno, substitui `_memory` e sai do modo de revisão. O teste existente de `room_cutouts_test.dart` (“modo Explorar: pinos Loci, cartao, revisao e editar”) confirma o contador atualizado (`Lembrou 1 • Esqueceu 1`) após “Lembrei”/“Esqueci”. O `0/0` observado no aparelho é compatível com a janela assíncrona enquanto o `UPDATE` não retorna (os botões ficam desabilitados e o cartão ainda mostra o valor antigo), não com um bug persistente de estado; nenhuma correção de código foi necessária.

## Implementação — catálogo puro

- `lib/geometry/prefabs.dart` (sem banco/UI) contém `PrefabTemplate`, `PrefabBounds`, `prefabCatalog`, `prefabByKey`, `prefabBoundsOf`, `instantiatePrefab` e `placePrefabAtFreePoint`.
- Catálogo com **5 prefabs** compostos por listas de `StructureBlock` relativos (origem no chão, `posY = 0`):
  - **Casa simples** — 7 blocos (fundação, quatro paredes, telhado e chaminé).
  - **Torre** — 6 blocos (base, dois corpos cilíndricos, cobertura cônica, mastro e bandeira).
  - **Portal / Arco** — 7 blocos (dois pedestais, dois pilares, viga, coroa e orbe).
  - **Ponte / Passarela** — 6 blocos (tabuleiro, três pilares e dois guarda-corpos).
  - **Planeta com anel** — 14 blocos (esfera, 12 segmentos de anel e lua).
- `prefabBoundsOf` calcula limites finitos considerando dimensões e `rotY`; `instantiatePrefab` aplica âncora X/Z, `structureId`, `sortOrder` sequencial e mantém o restante do bloco. `placePrefabAtFreePoint` testa âncoras em grade de 2 m (origem primeiro, até 12 anéis) e escolhe o primeiro ponto sem sobreposição com os blocos existentes via `overlapsAny`; se não houver vaga, devolve `null`.

## Implementação — inserção na gaveta

- `lib/screens/structure_screen.dart` importa o catálogo e ganhou `_prefabIcon`, `_showPrefabSheet` e `_addPrefab`.
- A gaveta `build_mode_drawer` continua com **176 dp** aberta e **80 dp** recolhida; o novo botão `drawer_prefab_button` (44 dp, `OutlinedButton.icon`, largura 100 dp) fica ao lado de `drawer_add_button` (116 dp) na mesma linha, tanto aberta quanto recolhida. O cartão do bloco selecionado continua na linha e rola horizontalmente quando necessário.
- A folha `prefab_sheet` lista os 5 prefabs com chave `prefab_option_<key>`, nome, quantidade de blocos e descrição; a lista é rolável e limitada a 80% da altura da tela.
- Ao escolher um prefab, `_addPrefab` lê os blocos atuais, calcula o ponto livre, grava todos em transação via `insertStructureBlocks`, seleciona o primeiro bloco criado, recarrega a estrutura (recalculando câmera quando não movida manualmente e `WalkWorld`) e mostra `[Prefab adicionado]`. Se não houver espaço, mostra `[Sem espaço livre]`.
- O desfazer remove todos os blocos do prefab e o refazer os reinsere com os mesmos ids. Os blocos são blocos comuns de `structure_blocks`: continuam compatíveis com Órbita, Andar, colisão, `cullBlocksByDistance`, edição individual e backup v10.

## Aninhamento — análise e opções para aprovação Nível 2

**Situação:** não implementado. A representação confiável de estrutura dentro de estrutura/planeta/portal exige mudança de banco e de backup; implementar por convenção em `label`/`image_path` ou reutilizar `scene_id` contaminaria dados e quebraria a UI de andares/órfãos. Nenhuma migração v15 ou alteração de backup v11 foi criada.

### Opção A — colunas em `structure_blocks` (recomendada para o escopo mínimo)

- **Schema v15 (aditivo):** `ALTER TABLE structure_blocks ADD COLUMN link_kind TEXT` e `ADD COLUMN linked_structure_id INTEGER`; valores de `link_kind`: `structure`, `planet`, `portal` (ou nulo). `linked_structure_id` aponta logicamente para `structures.id`.
- **Modelo:** `StructureBlock` ganha `linkKind`/`linkedStructureId`, com `fromMap`, `toMap` e `copyWith` (incluindo limpeza); `DatabaseHelper` mantém CRUD atual e faz a migração `oldVersion < 15`.
- **Backup v11:** `structureBlocks` exporta os dois novos campos; importação v1–v10 trata ambos como nulos; v11 valida `link_kind` e referência a estrutura existente no arquivo. Exportação/importação continuam aceitando formatos antigos; `v12+` rejeitada.
- **UI/navegação:** um bloco com vínculo pode abrir `StructureScreen` do alvo por `Navigator.push`, mantendo a tela de origem montada (câmera, seleção e pose de Andar preservadas na volta); a pose de Andar do alvo já é isolada por `WalkPoseSession` (estrutura/criação). Excluir alvo limpa o vínculo e pode virar aviso de órfão.
- **Impacto:** menor número de arquivos e consulta direta por bloco; `planet` já existe em `structures.kind`, então o tipo do alvo pode ser reaproveitado ou validado junto com `link_kind`. Migração só adiciona colunas.

### Opção B — tabela `structure_block_links`

- **Schema v15 (aditivo):** criar `structure_block_links (block_id INTEGER PRIMARY KEY, target_structure_id INTEGER NOT NULL, link_kind TEXT NOT NULL)`, com índices/validações de integridade; nenhuma coluna nova em `structure_blocks`.
- **Modelo/serviços:** novo modelo/repositório de vínculo; consultas de blocos precisam de join ou segunda leitura; `replaceAllData`, exportação, importação e exclusão de bloco/estrutura precisam limpar/validar a tabela.
- **Backup v11:** nova lista `structureBlockLinks` no JSON; importação v1–v10 trata lista ausente como vazia; valida `block_id`/`target_structure_id` contra os blocos/estruturas do arquivo.
- **UI/navegação:** mesmo fluxo de navegação e retorno da Opção A.
- **Impacto:** mais normalizado e extensível para múltiplos vínculos/portais por bloco, porém exige mais pontos de alteração (CRUD, backup, importação, testes) para o mesmo resultado mínimo. Também exige schema v15/backup v11.

**Decisão pendente:** aprovação Nível 2 para escolher A ou B e autorizar schema v15/backup v11. Até a aprovação, a parte de aninhamento permanece parada e o Passo B não é iniciado.

## Testes e validação

- **Análise estática:** `~/flutter/bin/flutter analyze --no-pub` → `No issues found! (ran in 81.1s)`.
- **`git diff --check`:** limpo ao final das alterações de código/docs.
- **Testes em partes (Termux, `--concurrency=1`):**
  - `test/prefabs_test.dart`: **6** testes verdes (chaves/nomes, bounds/dimensões finitas e `posY >= 0`, ausência de sobreposição interna, instanciação relativa, ponto livre sobre bloco existente e âncora na origem vazia).
  - `test/build_mode_test.dart`: **13** testes verdes (inclui seleção/inserção de prefab em 360×640, sem `takeException`, com 7 blocos inseridos sem sobreposição e gaveta ≤176 dp).
  - `test/walk_mode_test.dart`: **7** testes verdes.
  - `test/door_flow_test.dart`: **14** testes verdes.
  - `test/widget_test.dart`: **41** testes verdes.
  - `test/room_cutouts_test.dart --plain-name "modo Explorar: pinos Loci, cartao, revisao e editar"`: **1** teste verde (contador de revisão inline após Lembrei/Esqueci).
- Nenhum schema, migração, backup ou importação foi alterado; os testes existentes de schema/backup/migração não foram executados nesta rodada.
- Commits de código: `4c0d556` (`S10.1: catalogo puro de prefabs`) e `971ac1d` (`S10.1: insercao de prefabs na gaveta de construcao`).

## Documentos

- `ARCHITECTURE.md`: seção S10.1 (prefabs e limites de aninhamento) e descrições de `prefabs.dart`, `StructureScreen` e `DatabaseHelper` atualizadas.
- `PROJECT_STATUS.md`: S10.1 entregue (prefabs), aninhamento pendente de aprovação, schema/backup mantidos em v14/v10, testes e pendências atualizados.
- `HANDOFF.md`: estado, próximo passo de aprovação Nível 2, testes e reports 32–48 atualizados.
- `ROADMAP.md`: S10.1 (prefabs) marcado como feito; aninhamento explicitamente bloqueado por schema v15/backup v11; Passo B/C não iniciados.
- `docs/IDEIAS.md`: registro curto do catálogo e da decisão de não alterar schema.
- Este relatório 48.

## Não verificado / limites

- Validação em aparelho físico do S10.1: posição visual dos prefabs inseridos no renderer, altura/aparência do botão `Prefab` na gaveta, rolagem da folha em 360×640 real e sensação de uso não foram observadas; os testes de widget cobrem layout, chaves, transação e ausência de overflow.
- O ponto livre é escolhido automaticamente pela grade de 2 m; não há posicionamento manual do prefab antes de inserir, e os blocos inseridos não ficam agrupados após inserção (só o desfazer/refazer trata o conjunto).
- O aninhamento não foi implementado e as opções A/B não foram testadas em código; dependem de aprovação Nível 2 para schema v15/backup v11.
- CI do push do S10.1: **não conferido** (`gh` sem login).
- Passo B e Passo C não foram iniciados.
