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

## Ciclo 02 — Em andamento
- [x] Importação de backup
- [x] Moldes de perspectiva v1 (f2ca6c6) e v1.1 (532e758)
- [x] Protótipo de quarto em primeira pessoa (85cdebc), testado no aparelho, CI verde
- [x] Planta com colunas (3c9564c), testada no aparelho
- [x] Assinatura fixa do APK (95b1d70); atualização por cima confirmada no aparelho
- [ ] Construtor de ambientes (próximo)

## Observações do teste do quarto
- Andar, virar e guardar memória funcionaram.
- Aviso "Chegue mais perto" continua na tela ao andar.
- Frestas escuras entre as tábuas do chão.
- Título da lista cortado pelo ícone temporário.
- Memórias do quarto não são salvas.

## Testes
35, executados em partes no Termux (a suíte completa pode travar no carregamento).

## Notas anteriores
- Ciclo 02 (item substituído): "- [ ] Molde de ambiente (próximo)".
- Próximo Ciclo (antes desta atualização): iniciar Ciclo 02 com Importação de Backup, refinamento do Modo Construtor, internacionalização/temas e planejamento do Zoom Fractal.
- Ciclo 02 (detalhe anterior): auditoria/saneamento/dumps/plano/file_picker/ImportService/replaceAllData/UI import/28 testes verdes/CI verde em 98cc3c6; Moldes Geométricos marcados como em andamento antes da entrega v1/v1.1 e do protótipo de quarto.
