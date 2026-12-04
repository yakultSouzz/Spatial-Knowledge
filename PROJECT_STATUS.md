# PROJECT STATUS

- Fase Atual: 8 (Ciclo 02 — em andamento)
- Ciclo: 02 (em andamento)
- Ambiente: Validado (Termux/PRoot aarch64)
- CI/CD: GitHub Actions (build release APK)

## Fases
- Fase 1: CONCLUÍDA
- Fase 2: CONCLUÍDA
- Fase 3: CONCLUÍDA
- Fase 4: CONCLUÍDA (Especificação/estrutura inicial)
- Fase 5: CONCLUÍDA (Implementação core do app)
- Fase 6: CONCLUÍDA (Funcionalidades MVP e refinamentos)
- Fase 7: CONCLUÍDA (MVP Validado / Handoff / Preparação Fase 2)

## Features Entregues
- Hub de Cenas (com estado vazio)
- Point-and-Click (sem zoom livre, com transições Fade)
- Efeito Parallax 2.5D (giroscópio)
- Objetos Customizados (PNG com escala, rotação e z-index)
- Modo Construtor (arrastar e posicionar objetos)
- Exportação de Backup (JSON via share sheet)
- Mapa do Universo (Graph View)

## Base Técnica
- SQLite v5 com migrações
- Rich Text em memórias (Flutter Quill) com imagens locais
- Portais entre cenas via `targetSceneId`
- CI/CD via GitHub Actions (release APK)

## Próximo Ciclo
- Iniciar Ciclo 02: Importação de Backup, refinamento do Modo Construtor, internacionalização/temas e planejamento do Zoom Fractal.

## Ciclo 02 — Em andamento
- **Fase 2 do Roadmap: Em andamento**
- [x] Auditoria inicial (commit da1d6dd)
- [x] Saneamento do ROADMAP (360° removido, Import e Moldes promovidos)
- [x] Dump de arquivos críticos
- [x] Plano de arquitetura do ImportService
- [x] Dependência file_picker adicionada
- [x] ImportService implementado (parse + preview + execute)
- [x] replaceAllData no DatabaseHelper
- [x] UI de importação (botão + dialog de preview)
- [x] 28 testes verdes (17 antigos + 10 import + 1 UI)
- [x] CI verde em 98cc3c6 (fix compileSdk 36 app + subprojetos)
- [ ] Moldes Geométricos de Perspectiva (em andamento)
