# Project Status - Spatial Knowledge

**Última atualização:** 2026-12-18

## Status Geral

- **Fase Atual:** 8 (Ciclo 02 — S8.1 a S8.5 entregues; Fase 9 pendente)
- **Ciclo:** 02 (em andamento)
- **Ambiente:** Validado (Termux/PRoot aarch64 para análise e testes; build release validado no CI)
- **CI/CD:** GitHub Actions — `build_apk.yml` verde no run `#88` (commit `7cb2fcb`, CMake 3.22.1 estabilizado)

## Funcionalidades Entregues

- Renderização 3D de ambientes com paredes, pisos, tetos e janelas.
- Objetos 3D para mobiliário e decoração com posicionamento e rotação.
- Sistema de navegação com controles de câmera e colisão básica.
- Efeitos visuais: iluminação, sombras e texturas.
- Interface de usuário para criação e edição de ambientes.
- Estruturas empilháveis, vista externa orbital e formas decorativas (S8.1–S8.3).
- Modo Construir com encaixe, duplicar, mover e desfazer (S8.4).
- Interface de construção finalizada com alternância Modo/Gaveta, cards de formas, mapa de estruturas read-only, pad de movimento e acento ciano (S8.5).
- Exportação e importação de backup `.zip` v7 com imagens; importação compatível com v1–v7.
- Portais entre ambientes com `targetSceneId` e encaixe por cena.

## Base Técnica

- Flutter/Dart com Riverpod para gerenciamento de estado.
- SQLite via `sqflite` com migrações (schema **v11**).
- Backups `.zip` versionados (**v7**) com imagens.
- Modelo de dados com cenas, objetos/portais, peças de estrutura, formas e uns.
- Padrão de cores ciano/ázul ciano `#00BCD4` para ações de construção/estruturas.
- CI/CD com GitHub Actions (`build_apk.yml`) — build Android release validado no run `#88`.
- Aviso não-bloqueante do KGP/`share_plus` monitorado; não impede build nem testes.

## Ciclo 02 — Estruturas Empilháveis e Formas

- [x] S8.1: Blocos/estruturas empilháveis + schema v10/backup v6.
- [x] S8.2: Vista externa orbital.
- [x] S8.2.1: Refinamentos de órbita/controles.
- [x] S8.3: Formas decorativas (box, cylinder, cone, sphere, plane) — schema v11/backup v7.
- [x] S8.4: Modo Construir com encaixe/duplicar/mover/desfazer.
- [x] S8.5: Interface de construção finalizada (cyan, gaveta 252 dp, mapa de estruturas).
- [x] Correção de CI: CMake 3.22.1 instalado/validado no workflow Android; run `#88` verde.
- [ ] Validação visual real da S8.5 no aparelho (cores, gaveta, pad, cards, mapa, hit-test de face).
- [ ] Fase 9 / Passo B: sala quadrada 6x6x3, grid de peças, moldes expandidos e schema v12.

## Testes

- Validação S8.5: `flutter analyze --no-pub` limpo (`No issues found!`).
- Testes por partes: 48 geometria, 65 banco, 7 build, 38 faces, 22 portais, 6 walker, 40 widget — todos passaram.
- `test/widget_test.dart` isolado: 40 passed.
- `git diff --check`: limpo.
- Build release Android: validado no GitHub Actions run `#88` (`completed successfully` em 8m21s).
- Não validado no aparelho físico após S8.5: acento ciano, gaveta, cards de formas, mapa de estruturas e hit-test de face.

## Notas Anteriores (histórico do Ciclo 01)

- Registro histórico: colisão básica, portais e exportação/importação em JSON; estados atuais estão nas seções acima.
- Itens antigos do teste do quarto não devem ser lidos como pendências atuais.

## Relatórios Relacionados

- `docs/reports/ciclo-02/32-s8-3-formas.md`
- `docs/reports/ciclo-02/33-s8-4-modo-construir.md`
- `docs/reports/ciclo-02/34-s8-5-interface-construcao.md`
- `docs/reports/ciclo-02/35-ci-cmake-3-22-1.md`
- `docs/reports/ciclo-02/36-doc-estado-s8-5-ci.md`

---

**Próximo passo:** validar a S8.5 no aparelho; em seguida iniciar Fase 9 / Passo B (sala 6x6x3, grid de peças e schema v12).
