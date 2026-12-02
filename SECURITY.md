# Política de Segurança (SECURITY)

Este repositório é público. Para manter a segurança do projeto e do desenvolvedor:

1. **NUNCA** commite chaves de API, senhas, tokens de acesso ou certificados digitais.
2. **NUNCA** commite arquivos `.env` ou configurações locais do ambiente (Termux, Android SDK, etc).
3. Toda configuração sensível deve ser gerenciada via variáveis de ambiente ou GitHub Secrets.
4. Se uma chave for exposta acidentalmente, ela deve ser revogada imediatamente e o histórico do Git limpo.
5. O código-fonte do SKE é focado em armazenamento local (SQLite), sem telemetria ou envio de dados para servidores externos nesta fase.
