# MAR • Portal do funcionário

App Flutter para Android e navegador. Com CPF e senha, o funcionário consulta os próprios EPIs e treinamentos, salva fichas de entrega em PDF e relata o estado de um EPI. Os perfis administrador e técnico de segurança consultam a área de gestão; as operações respeitam as permissões da API principal. O catálogo de NRs não aparece para funcionários.

## Desenvolvimento

1. Inicie a API de `tst_app_backend` na porta 8080.
2. No emulador Android, execute `flutter run`. O endereço padrão é `http://10.0.2.2:8080/api/`.
3. Para usar outra API, execute `flutter run --dart-define=MAR_API_URL=https://seu-backend/api/`. Em modo release o endereço padrão é a API móvel no Render, via HTTPS.

Use o e-mail cadastrado em **Esqueci minha senha**. A entrega das instruções depende da configuração de e-mail da API principal. A sessão fica em memória. Funcionários, RH e gerência consultam os próprios registros; administradores e técnicos de segurança têm acesso às telas de gestão conforme suas permissões. O relato aceita situação e comentário, conforme o contrato da API.

O administrador pode cadastrar e editar EPIs, registrar entregas com ficha PDF opcional, substituições e descartes, manter NRs e funcionários, definir senhas, criar e editar turmas e marcar presença. A edição de uma turma depende da nova rota da API principal e é bloqueada após o registro de presença. Os funcionários podem baixar fichas vinculadas às suas entregas.

A comparação com o escopo web e as dependências de implantação estão em [COMPARACAO-WEB.md](COMPARACAO-WEB.md).

Os arquivos Android do projeto já estão versionados. O Flutter gera o Gradle Wrapper e os arquivos locais necessários durante a compilação; não é preciso executar `flutter create .`. O APK de teste usa a assinatura de depuração configurada no projeto, portanto uma distribuição permanente exige uma chave própria de release.

## Versão web

O Render compila o Flutter Web pelo `Dockerfile`. O nginx serve o aplicativo
e encaminha `/api/` à API móvel existente, mantendo a mesma origem no
navegador. O acesso pelo Windows funciona no Edge ou no Chrome.

Para gerar os arquivos web localmente, execute `flutter build web`.
Em desenvolvimento, `MAR_API_URL` pode apontar para uma API que autorize a
origem do navegador.
