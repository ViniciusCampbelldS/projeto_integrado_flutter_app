# Comparação com a versão web

O aplicativo mantém o escopo mobile existente: portal pessoal de EPIs, fichas e treinamentos, mais gestão de EPIs, turmas, NRs e funcionários. Ele não implementa todas as telas da web, como históricos e relatórios de exportação.

| Área | Situação anterior no aplicativo | Alinhamento |
| --- | --- | --- |
| Acesso | Apenas funcionário e administrador | TST e administrador usam a área de gestão; funcionário, RH e gerência usam o portal pessoal. A API principal continua autorizando cada operação. |
| Início | Atalhos pessoais ou lista administrativa | Saudação, conformidade global e, na área de gestão, indicadores e pendências recolhidas. |
| NRs | Número era enviado no campo `id` e não podia ser editado | ID gerado pela API; `numero` editável e números repetidos permitidos. |
| CA e avisos | Nome podia ser alterado para um CA existente; não havia tela de avisos | Consulta de CAs, preenchimento do nome bloqueado para CA existente e edição de nome e dias de aviso. |
| Treinamentos | Vencimento ausente não indicava situação em dia | NR sem validade não vence; o portal recebe o vencimento ajustado pela API principal. |

A API móvel encaminha as requisições à API principal. As alterações na API principal devem ser implantadas antes do backend móvel e do aplicativo atualizado. A mudança não requer migração ou alteração de dados no Supabase.
