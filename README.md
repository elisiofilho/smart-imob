# Smart Imob

Aplicação Rails para a operação comercial da imobiliária Maison. A aplicação inclui acesso de gestores e corretores, cadastro de corretores e carteira comercial.

## Desenvolvimento local

Use Ruby 3.4.13 e PostgreSQL. A validação local usou Rails 8.1.4.1 e PostgreSQL 15.

```sh
bundle install
bin/rails db:prepare
RAILS_ENV=test bin/rails db:prepare
bin/rails test
bin/rails server
```

Os bancos locais são `smart_imob_development` e `smart_imob_test`. Para configurar a conexão ao PostgreSQL, use `PGHOST`, `PGPORT`, `PGUSER` e `PGPASSWORD`. As URLs locais explícitas ignoram uma eventual `DATABASE_URL` herdada do SIS.

## Primeiro gestor

Forneça `SMART_IMOB_MANAGER_EMAIL` e `SMART_IMOB_MANAGER_PASSWORD` ao rodar `bin/rails db:seed`. A senha deve ter pelo menos 12 caracteres. `SMART_IMOB_MANAGER_NAME` é opcional. Passe as credenciais pelo ambiente, sem salvá-las no Git. Repetir o seed com o mesmo e-mail de gestor preserva a conta existente. Use o e-mail e a senha configurados para entrar e abra **Corretores** para cadastrar a equipe.

Para provisionar também um corretor por seed, forneça `SMART_IMOB_BROKER_EMAIL` e `SMART_IMOB_BROKER_PASSWORD`. `SMART_IMOB_BROKER_NAME` é opcional. O seed preserva contas existentes com o mesmo e-mail e perfil.

O corretor entra com o e-mail e a senha inicial definidos no cadastro. As rotas de listagem e cadastro exigem uma conta ativa de gestor. A rota `/up` verifica se a aplicação iniciou.

Consulte o [handoff](Smart_Imob_Handoff.md) para o contexto e as próximas entregas.

## Carteira comercial

Em **Carteira de leads**, o corretor vê suas oportunidades e pode registrar um lead com nome, telefone, empreendimento opcional e horário de entrada em Maceió. O gestor vê a carteira da equipe e pode atribuir ou reatribuir oportunidades a corretores ativos.

Na ficha, registre o primeiro contato, atualize a etapa e agende ou conclua a próxima ação. A carteira tem filtros de retornos de hoje e atrasados. O histórico mostra autor, responsável, horário da movimentação e horário de lançamento.

## Validação desta entrega

`bin/rails test` passou com 4 testes e 96 asserções. A suíte cobre autenticação, cadastro de corretores, isolamento das carteiras, atribuição, lançamento tardio, histórico, filtros de retorno e conclusão de ação. `bin/rubocop` e `bin/rails zeitwerk:check` passaram.
A rota `/up` retornou HTTP 200 após a migração de desenvolvimento. A validação visual ficou pendente por indisponibilidade do serviço de acesso ao navegador.
