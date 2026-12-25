# HANDOFF - Spatial Knowledge

**Data:** 2026-12-24
**Ciclo:** 02 (S8.1 a S10.2 entregues; aninhamento concluído pela Opção A; Passo B e Passo C não iniciados) — CI do push da S10.2 a confirmar

## Visão Geral do Projeto

- **Objetivo:** app Flutter para criar, visualizar e navegar ambientes 3D interativos no dispositivo, com foco em uma ferramenta de construção de "salas" para assistir vídeos, representar ambientes reais e criar espaços lúdicos.
- **Plataforma:** Android (com suporte multiplataforma via Flutter).

## Status Atual

- **Fase:** 10 em andamento (Ciclo 02); S10.1 e S10.2 concluídas; próximo Passo B não iniciado.
- **Schema:** SQLite v15 (`structure_blocks.door_face`, `link_kind`, `linked_structure_id`, além de `object_memories` + `room_objects.billboard`).
- **Backup:** `.zip` v11 com imagens de objetos/memórias, `structureBlocks.door_face`, `link_kind` e `linked_structure_id`; importação compatível com v1–v11 (v12+ rejeitada).
- **CI:** `.github/workflows/build_apk.yml` estabilizado com CMake 3.22.1 (run `#88` verde em `7cb2fcb`); S10.1 (`9718720`) informada como CI verde e validada em aparelho físico; CI do push da S10.2 a confirmar (`gh` sem login — não conferido).
- **Análise:** `flutter analyze --no-pub` limpo (`No issues found!`, 88.6s); `git diff --check` limpo; testes do S10.2 em partes verdes: `database_v14_migration_test.dart` 1, `nested_structure_test.dart` 2 (1 puro + 1 widget 360×640), `backup_service_test.dart` 11, `import_service_test.dart` 40, `build_mode_test.dart` 13, `walk_mode_test.dart` 7, `door_flow_test.dart` 14, `prefabs_test.dart` 6 e `widget_test.dart` 41.
- **Pendência crítica:** validação visual real no aparelho da S8.5/S8.5.1/S9.1/S9.1.1/S9.2/S9.3.1/S9.3.2/S9.3.2.1/S9.3.3/S9.4/S10.1 (itens já listados) e da S10.2 (seção Vínculo, dropdown de alvo, botão Abrir vínculo/Entrar e navegação para estrutura aninhada com retorno preservando câmera/seleção/pose). CI do push da S10.2 a confirmar (`gh` sem login — não verificado).
- **Aviso não-bloqueante:** KGP/`share_plus` (`WARNING`); não impede build nem testes.

## Mudança de Direção (histórico)

- Decisão anterior de abandonar o login e focar no aplicativo Android sem autenticação; mantida.
- Ambiente de desenvolvimento validado em Termux/PRoot aarch64; não mover o repositório para dentro do proot-distro.

## Arquitetura Atual

- **Gerenciamento de estado:** Riverpod.
- **Renderização 3D:** Flutter/Skia Canvas customizado, com hover/hit-test, seleção, arraste, rotação e ordem de desenho por face/triângulo (`draw_order.dart`) sobre a interface `ViewCamera`; `OrbitCamera` (órbita) e `WalkCamera` (primeira pessoa, S9.3.1) compartilham projeção, hit-test e ordenação.
- **Persistência:** SQLite (`sqflite`) com migrações — schema v15.
- **Backup:** `.zip` v11 com imagens, importação v1–v11.
- **Estruturas:** peças empilháveis, vista externa orbital, formas box/cylinder/cone/sphere/plane e mapa de estruturas read-only; **S9.3.1** acrescenta modo Andar por fora com chão plano/infinito em grade alinhada, `WalkWorld` (colisão círculo-OBB com deslizamento; só base < 2,0 m bloqueia; blocos acima passam por baixo), culling a 300 m e alternador Órbita | Andar; **S9.3.2** marca porta em uma face do bloco, desenha contorno dourado na vista externa, mostra `Entrar` perto da porta, faz fade até `RoomScreen` na entrada correspondente e retorna por `Sair` à pose externa; **S9.3.2.1** refina título/barras/carregamento, pré-carrega a sala com teto de 1,5 s e scrim `structure_door_scrim`, e desenha a porta por dentro com `Sair` flutuante a ≤1,5 m (sem schema/backup novos); **S9.3.3** restaura/grava a pose de Andar em `WalkPoseSession` (memória/sessão, sem banco) e otimiza culling, grade e ordem de desenho sem mudar o comportamento; **S9.4** compacta a gaveta de construção (176 dp aberta/80 dp recolhida) e transforma os ambientes do hub em carrossel horizontal; **S10.1** adiciona catálogo puro de 5 prefabs (Casa simples, Torre, Portal / Arco, Ponte / Passarela, Planeta com anel) e botão `drawer_prefab_button` na gaveta com folha `prefab_sheet` inserindo blocos comuns em ponto livre, sem schema/backup novos; **S10.2** adiciona vínculo a estrutura/planeta/portal em `structure_blocks` (`link_kind`/`linked_structure_id`, schema v15/backup v11), limpeza de vínculos ao excluir a estrutura-alvo e navegação para a estrutura aninhada via `structure_open_link_button`.
- **Sala:** recortes PNG da galeria e objetos soltos (S9.1/S9.1.1, schema v12/backup v8); **S9.2** acrescenta memória por recorte (`object_memories`, `image_path` própria, tags, revisão), número Loci estável por ambiente, billboard e modo Explorar com pinos/cartão/editor (schema v13/backup v9).
- **Aninhamento S10.2:** `StructureBlock` tem `linkKind`/`linkedStructureId`; exclusão de estrutura limpa vínculos que apontavam para ela; importação v1–v11 aceita e sanitiza vínculos inválidos com aviso; formulário de forma decorativa tem `block_link_kind_selector`/`block_link_target_selector`; folha do bloco abre o alvo com `structure_open_link_button` (44 dp, “Entrar” para portal) e a volta preserva estado da origem.
- **Interface:** Modo Construir/Gaveta recolhível por arrasto, chip de dica único, cards de formas, acento ciano `#00BCD4`, pad de movimento e ações de duplicar/mover/desfazer. A câmera reenquadra sozinha ao mudar a área visível só enquanto o usuário não a moveu manualmente. Em S9.3.1, Andar usa barra Passo ◀/▶ (repetição ao segurar), Reposicionar, arraste yaw/pitch e a mesma folha de bloco com “Entrar”. Em S9.3.2, o seletor de porta fica no formulário de andar, `Entrar` aparece ao se aproximar e `Sair` existe só na sala aberta por porta. Em S9.3.2.1, o título da sala usa `FittedBox(scaleDown)`, `Sair` é ícone com tooltip, a barra de comandos fica compacta/rolável, o carregamento usa barra fina, a sala pré-carrega antes do push e a porta é visível por dentro com botão flutuante de saída por proximidade. Em S9.3.3, a pose de Andar é restaurada ao reabrir a estrutura e salva a cada passo/arraste/Reposicionar/porta, sem persistir entre execuções do app. Em S9.4, a gaveta de construção fica compacta (176/80 dp), a gaveta de recortes recolhe por arrasto (220/46 dp) mantendo os controles secundários visíveis e o hub mostra ambientes em carrossel horizontal (`scene_carousel`). Em S10.1, o botão `drawer_prefab_button` (44 dp) fica ao lado de Adicionar sem aumentar a gaveta e abre a folha de prefabs, que insere o conjunto como blocos decorativos comuns com desfazer/refazer em lote. Em S10.2, o formulário de forma decorativa tem `block_link_kind_selector` (Nenhum/Estrutura/Planeta/Portal) e `block_link_target_selector`, e a folha do bloco abre o alvo com `structure_open_link_button` (44 dp, “Entrar” para portal), preservando câmera, seleção e pose de Andar ao voltar.
- **Portais:** `targetSceneId` em portais e peças de cena.

## Base de Conhecimento (carregada anteriormente)

- Documentação técnica e exemplos de código sobre: Flutter, Dart, Riverpod, SQLite/sqflite, Canvas/Skia, animações, gestos, renderização 3D e padrões de arquitetura.
- Fluxos de dados e estado, gerenciamento de memória e otimização de performance.
- Estratégias de teste com `flutter_test` e widgets de teste.
- PRs anteriores revisados para compreensão de padrões de código e evolução do projeto.

## Conjunto de Ferramentas (disponível anteriormente)

- Flutter SDK: `"$HOME/flutter/bin/flutter"`.
- Git e GitHub Actions para CI/CD.
- Termux/PRoot aarch64 como ambiente de shell; `flutter analyze --no-pub`, testes e build Android já executados.

## Diretrizes de Desenvolvimento

- Seguir padrões de código e estilo do projeto; não introduzir novas bibliotecas sem necessidade.
- Fazer alterações pequenas e incrementais, com testes e validação frequente.
- Validar cada mudança com `git diff --check` e `"$HOME/flutter/bin/flutter" analyze --no-pub` quando aplicável.
- Evitar `pkill`, não mover o repositório para dentro do proot-distro e não expor segredos/keystore.
- Não commitar alterações sem autorização explícita do usuário.

## Estado Anterior (histórico — Ciclo 01)

### Debug e Funcionalidades Básicas

- Debug switch implementado via `ref.watch(debugProvider)`.
- Contador de FPS exibido junto ao switch de debug.
- Garrafas e cadeira adicionadas ao ambiente, com hit-test para fechar menus.
- Sistema de colisão implementado (paredes, limites e mobiliário).
- Melhorias de parallax e perspectiva aplicadas.
- Estrutura do projeto reorganizada.

### Portais e Ambientes

- Portais implementados para transição entre ambientes, com navegação por node.
- Nós de portais e lógica de posicionamento/rotação ajustados.
- Sistema de grid para layouts e ajustes de escala.

### Interface e Editor

- Janelas adicionadas às paredes.
- Sistema de seleção de paredes e objetos implementado.
- Movimentação de paredes implementada com snapped 1.0 e teclas WASD.
- Sistema de Salvar e Carregar implementado via JSON (histórico; estado atual é backup `.zip` v7).
- Exportação/importação de backup migrada para `.zip` com imagens.

## Próximos Passos

1. Validar S10.2 em aparelho físico (seção Vínculo, dropdown de alvo, botão Abrir vínculo/Entrar e navegação para estrutura aninhada com retorno preservando câmera/seleção/pose) e conferir CI do push.
2. Iniciar o Passo B (mundos e pastas) conforme cronograma, sem misturar Passo C.
3. Manter o Passo C (notas, busca, grafo, rota numerada) não iniciado até a etapa correspondente.
4. Continuar atualizando `PROJECT_STATUS.md`, `ARCHITECTURE.md`, `ROADMAP.md`, `HANDOFF.md` e relatórios após cada marco.

## Instruções para Próximo CTO/PM

- Antes de retomar código, ler `PROJECT_STATUS.md`, `HANDOFF.md`, `ARCHITECTURE.md`, `ROADMAP.md` e reports 32–49.
- Confirmar o estado com `git log --oneline -5`, `git status -sb` limpo e relatório mais recente; S10.2 já está entregue e o próximo marco é o Passo B.
- Validar S10.2 (e as entregas anteriores ainda não verificadas) no aparelho antes de declarar a fase totalmente fechada; CIs e testes widget não substituem essa verificação.
- Schema atual é v15/backup v11 (importação v1–v11, v12+ rejeitada); não iniciar Passo B/C sem pedido explícito; não criar `world_id` ainda.
- Não reverter as correções de S8.5/CI; usar `git revert` se alguma mudança precisar ser desfeita.
- Não expor segredos/keystore e não executar `pkill` ou mover o projeto para dentro do proot-distro.

## Histórico Detalhado do Ciclo 01/02

- Consulte `docs/reports/ciclo-01/` e `docs/reports/ciclo-02/` para decisões e evidências anteriores.
- Reports atuais: `32-s8-3-formas.md` a `49-s10-2-aninhamento.md`, em `docs/reports/ciclo-02/`.
