# HANDOFF - Spatial Knowledge

**Data:** 2026-12-21
**Ciclo:** 02 (em andamento — S8.1 a S9.2 entregues; CI do S9.2 a confirmar)

## Visão Geral do Projeto

- **Objetivo:** app Flutter para criar, visualizar e navegar ambientes 3D interativos no dispositivo, com foco em uma ferramenta de construção de "salas" para assistir vídeos, representar ambientes reais e criar espaços lúdicos.
- **Plataforma:** Android (com suporte multiplataforma via Flutter).

## Status Atual

- **Fase:** 9 em andamento (Ciclo 02); S9.2 concluído; próximo marco é S9.3 (mundo contínuo interior/exterior).
- **Schema:** SQLite v13 (`object_memories` + `room_objects.billboard`).
- **Backup:** `.zip` v9 com imagens de objetos e memórias; importação compatível com v1–v9 (v10+ rejeitada).
- **CI:** `.github/workflows/build_apk.yml` estabilizado com CMake 3.22.1 (run `#88` verde em `7cb2fcb`); run do push do S9.2 ainda a confirmar.
- **Análise:** `flutter analyze --no-pub` limpo; `git diff --check` limpo.
- **Pendência crítica:** validação visual real no aparelho da S8.5/S8.5.1/S9.1/S9.1.1/S9.2 (cores, gaveta recolhível, chip, campo "Prof.", ordem de desenho, pad, mapa, hit-test de face, marcador Loci na Planta, pinos 44×48, cartão/revisão e billboard ao andar).
- **Aviso não-bloqueante:** KGP/`share_plus` (`WARNING`); não impede build nem testes.

## Mudança de Direção (histórico)

- Decisão anterior de abandonar o login e focar no aplicativo Android sem autenticação; mantida.
- Ambiente de desenvolvimento validado em Termux/PRoot aarch64; não mover o repositório para dentro do proot-distro.

## Arquitetura Atual

- **Gerenciamento de estado:** Riverpod.
- **Renderização 3D:** Flutter/Skia Canvas customizado, com hover/hit-test, seleção, arraste, rotação e ordem de desenho por face/triângulo (`draw_order.dart`).
- **Persistência:** SQLite (`sqflite`) com migrações — schema v13.
- **Backup:** `.zip` v9 com imagens, importação v1–v9.
- **Estruturas:** peças empilháveis, vista externa orbital, formas box/cylinder/cone/sphere/plane e mapa de estruturas read-only.
- **Sala:** recortes PNG da galeria e objetos soltos (S9.1/S9.1.1, schema v12/backup v8); **S9.2** acrescenta memória por recorte (`object_memories`, `image_path` própria, tags, revisão), número Loci estável por ambiente, billboard e modo Explorar com pinos/cartão/editor (schema v13/backup v9).
- **Interface:** Modo Construir/Gaveta recolhível por arrasto, chip de dica único, cards de formas, acento ciano `#00BCD4`, pad de movimento e ações de duplicar/mover/desfazer. A câmera reenquadra sozinha ao mudar a área visível só enquanto o usuário não a moveu manualmente.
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

1. Validar a S8.5/S8.5.1, a S9.1, a S9.1.1 e a S9.2 no aparelho real: alternância Modo/Gaveta, cores ciano, gaveta recolhível, chip, campo "Prof.", ordem de desenho, cards de formas, pad, mapa, hit-test de face, marcador Loci, pinos/cartão/revisão e billboard.
2. S9.3: mundo contínuo interior/exterior.
3. S9.4: gavetas inferiores e carrossel de salas.
4. Depois: prefabs; estrutura dentro de estrutura/planeta/portal; Passo B (mundos e pastas); Passo C (notas, busca, grafo, rota numerada).
5. Continuar atualizando `PROJECT_STATUS.md`, `ARCHITECTURE.md` e relatórios após cada marco.

## Instruções para Próximo CTO/PM

- Antes de retomar código, ler `PROJECT_STATUS.md`, `HANDOFF.md`, `ARCHITECTURE.md`, `ROADMAP.md` e reports 32–41.
- Confirmar que o repositório está em `d309ae8` (ou commit de docs posterior) e que `git status -sb` está limpo/sem alterações não revisadas.
- Validar S8.5/S8.5.1/S9.1/S9.1.1/S9.2 no aparelho antes de declarar a Fase 9 totalmente fechada; CIs e testes widget não substituem essa verificação.
- Não reverter as correções de S8.5/CI; usar `git revert` se alguma mudança precisar ser desfeita.
- Não expor segredos/keystore e não executar `pkill` ou mover o projeto para dentro do proot-distro.

## Histórico Detalhado do Ciclo 01/02

- Consulte `docs/reports/ciclo-01/` e `docs/reports/ciclo-02/` para decisões e evidências anteriores.
- Reports atuais: `32-s8-3-formas.md`, `33-s8-4-modo-construir.md`, `34-s8-5-interface-construcao.md`, `35-ci-cmake-3-22-1.md`, `36-doc-estado-s8-5-ci.md`, `37-refino-ui-s8-5.md`, `38-s8-5-1-ordem-de-desenho-e-gaveta.md`, `39-s9-1-recortes-na-sala.md`, `40-s9-1-1-refinos-recortes.md`, `41-s9-2-explorar-memoria.md`.
