# HANDOFF - Spatial Knowledge

**Data:** 2026-12-18
**Ciclo:** 02 (em andamento — S8.1 a S8.5 entregues; CI verde)

## Visão Geral do Projeto

- **Objetivo:** app Flutter para criar, visualizar e navegar ambientes 3D interativos no dispositivo, com foco em uma ferramenta de construção de "salas" para assistir vídeos, representar ambientes reais e criar espaços lúdicos.
- **Plataforma:** Android (com suporte multiplataforma via Flutter).

## Status Atual

- **Fase:** 8 concluída (Ciclo 02); Fase 9 pendente.
- **Schema:** SQLite v11.
- **Backup:** `.zip` v7 com imagens; importação compatível com v1–v7.
- **CI:** `.github/workflows/build_apk.yml` estabilizado com CMake 3.22.1; commit `7cb2fcb`; run GitHub Actions `#88` `completed successfully` em 8m21s.
- **Análise:** `flutter analyze --no-pub` limpo; `git diff --check` limpo.
- **Pendência crítica:** validação visual real da S8.5 no aparelho (cores, gaveta 252 dp, cards de formas, pad de movimento, mapa de estruturas e hit-test de face).
- **Aviso não-bloqueante:** KGP/`share_plus` (`WARNING`); não impede build nem testes.

## Mudança de Direção (histórico)

- Decisão anterior de abandonar o login e focar no aplicativo Android sem autenticação; mantida.
- Ambiente de desenvolvimento validado em Termux/PRoot aarch64; não mover o repositório para dentro do proot-distro.

## Arquitetura Atual

- **Gerenciamento de estado:** Riverpod.
- **Renderização 3D:** Flutter/Skia Canvas customizado, com hover/hit-test, seleção, arraste e rotação.
- **Persistência:** SQLite (`sqflite`) com migrações — schema v11.
- **Backup:** `.zip` v7 com imagens, importação v1–v7.
- **Estruturas:** peças empilháveis, vista externa orbital, formas box/cylinder/cone/sphere/plane e mapa de estruturas read-only.
- **Interface:** Modo Construir/Gaveta, cards de formas, acento ciano `#00BCD4`, pad de movimento e ações de duplicar/mover/desfazer.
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

1. Validar a S8.5 no aparelho real: alternância Modo/Gaveta, cores ciano, cards de formas, pad de movimento, mapa de estruturas e hit-test de face em moldes.
2. Iniciar Fase 9 / Passo B: sala quadrada 6x6x3, grid de peças, moldes expandidos e schema v12.
3. S9.1: tipagem semântica de moldes (floor/wall/wall_window/ceiling/wall_half/door/roof).
4. S9.2: grid vertical de peças na criação de ambientes.
5. S9.3: template de sala 6x6x3 com piso/forro/4 paredes/janelas/porta.
6. S9.4: colisão expanded por `Aabb2` (concluída no planejamento; validar integração com a Fase 9).
7. Continuar atualizando `PROJECT_STATUS.md`, `ARCHITECTURE.md` e relatórios após cada marco.

## Instruções para Próximo CTO/PM

- Antes de retomar código, ler `PROJECT_STATUS.md`, `HANDOFF.md`, `ARCHITECTURE.md`, `ROADMAP.md` e reports 32–36.
- Confirmar que o repositório está em `7cb2fcb` ou posterior e que `git status -sb` está limpo/sem alterações não revisadas.
- Validar a S8.5 no aparelho antes de declarar a Fase 8 totalmente fechada; CIs e testes widget não substituem essa verificação.
- Não reverter as correções de S8.5/CI; usar `git revert` se alguma mudança precisar ser desfeita.
- Não expor segredos/keystore e não executar `pkill` ou mover o projeto para dentro do proot-distro.

## Histórico Detalhado do Ciclo 01/02

- Consulte `docs/reports/ciclo-01/` e `docs/reports/ciclo-02/` para decisões e evidências anteriores.
- Reports atuais: `32-s8-3-formas.md`, `33-s8-4-modo-construir.md`, `34-s8-5-interface-construcao.md`, `35-ci-cmake-3-22-1.md`, `36-doc-estado-s8-5-ci.md`.
