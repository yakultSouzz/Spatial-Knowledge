# HANDOFF - Spatial Knowledge

**Data:** 2026-12-19
**Ciclo:** 02 (em andamento — S8.1 a S8.5.1 entregues; CI verde)

## Visão Geral do Projeto

- **Objetivo:** app Flutter para criar, visualizar e navegar ambientes 3D interativos no dispositivo, com foco em uma ferramenta de construção de "salas" para assistir vídeos, representar ambientes reais e criar espaços lúdicos.
- **Plataforma:** Android (com suporte multiplataforma via Flutter).

## Status Atual

- **Fase:** 8 concluída (Ciclo 02); S9.1 é o próximo marco na ordem combinada abaixo.
- **Schema:** SQLite v11.
- **Backup:** `.zip` v7 com imagens; importação compatível com v1–v7.
- **CI:** `.github/workflows/build_apk.yml` estabilizado com CMake 3.22.1; commit `7cb2fcb`; run GitHub Actions `#88` `completed successfully` em 8m21s.
- **Análise:** `flutter analyze --no-pub` limpo; `git diff --check` limpo.
- **Pendência crítica:** validação visual real da S8.5/S8.5.1 no aparelho (cores, gaveta recolhível, chip de dica, campo "Prof.", ordem de desenho, cards de formas, pad de movimento, mapa de estruturas e hit-test de face com a gaveta aberta e recolhida).
- **Aviso não-bloqueante:** KGP/`share_plus` (`WARNING`); não impede build nem testes.

## Mudança de Direção (histórico)

- Decisão anterior de abandonar o login e focar no aplicativo Android sem autenticação; mantida.
- Ambiente de desenvolvimento validado em Termux/PRoot aarch64; não mover o repositório para dentro do proot-distro.

## Arquitetura Atual

- **Gerenciamento de estado:** Riverpod.
- **Renderização 3D:** Flutter/Skia Canvas customizado, com hover/hit-test, seleção, arraste, rotação e ordem de desenho por face/triângulo (`draw_order.dart`).
- **Persistência:** SQLite (`sqflite`) com migrações — schema v12.
- **Backup:** `.zip` v8 com imagens, importação v1–v8.
- **Estruturas:** peças empilháveis, vista externa orbital, formas box/cylinder/cone/sphere/plane e mapa de estruturas read-only.
- **Sala:** recortes PNG da galeria e objetos soltos (schema v12/backup v8); S9.1.1 refina nome padrão, dicas, marcador com miniatura e toque de 44 dp, abas compactas e folha de edição com rodapé fixo.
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

1. Validar a S8.5/S8.5.1, a S9.1 e a S9.1.1 no aparelho real: alternância Modo/Gaveta, cores ciano, gaveta recolhível por arrasto, chip de dica, campo "Prof.", ordem de desenho por face, cards de formas, pad de movimento, mapa de estruturas e hit-test de face com a gaveta aberta e recolhida.
2. S9.2: modo Explorar com cartão de memória e âncoras Loci.
3. S9.3: mundo contínuo interior/exterior.
4. S9.4: gavetas inferiores e carrossel de salas.
6. Depois: prefabs; estrutura dentro de estrutura/planeta/portal; Passo B (mundos e pastas); Passo C (notas, busca, grafo, rota numerada).
7. Continuar atualizando `PROJECT_STATUS.md`, `ARCHITECTURE.md` e relatórios após cada marco.

## Instruções para Próximo CTO/PM

- Antes de retomar código, ler `PROJECT_STATUS.md`, `HANDOFF.md`, `ARCHITECTURE.md`, `ROADMAP.md` e reports 32–38.
- Confirmar que o repositório está em `7cb2fcb` ou posterior e que `git status -sb` está limpo/sem alterações não revisadas.
- Validar a S8.5/S8.5.1 no aparelho antes de declarar a Fase 8 totalmente fechada; CIs e testes widget não substituem essa verificação.
- Não reverter as correções de S8.5/CI; usar `git revert` se alguma mudança precisar ser desfeita.
- Não expor segredos/keystore e não executar `pkill` ou mover o projeto para dentro do proot-distro.

## Histórico Detalhado do Ciclo 01/02

- Consulte `docs/reports/ciclo-01/` e `docs/reports/ciclo-02/` para decisões e evidências anteriores.
- Reports atuais: `32-s8-3-formas.md`, `33-s8-4-modo-construir.md`, `34-s8-5-interface-construcao.md`, `35-ci-cmake-3-22-1.md`, `36-doc-estado-s8-5-ci.md`, `37-refino-ui-s8-5.md`, `38-s8-5-1-ordem-de-desenho-e-gaveta.md`, `39-s9-1-recortes-na-sala.md`, `40-s9-1-1-refinos-recortes.md`.
