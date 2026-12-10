# Smart Imob

Aplicação Rails para a operação comercial da imobiliária Maison. A aplicação inclui cinco perfis (administrador, supervisor, gerente, corretor e SDR), times, carteira comercial, plantões, atendimentos, painel de atividade, catálogo de empreendimentos e wiki.

## Desenvolvimento local

Use Ruby 3.4.13 e PostgreSQL 15 com suporte a ICU para as buscas do catálogo e da wiki. A CI usa a mesma versão principal do PostgreSQL. Ao atualizar essa versão, alinhe o ambiente local e a CI no mesmo PR e revise o `db/schema.rb` gerado após as migrações.

```sh
bundle install
bin/rails db:prepare
RAILS_ENV=test bin/rails db:prepare
bin/rails test
bin/dev
```

No macOS com PostgreSQL 15 via Homebrew, `bin/dev` inicia o serviço quando necessário, aguarda a porta 5432 e sobe o Rails. Para usar outra instância, informe `PGHOST` ou `PGPORT` ao executar o comando.

Os bancos locais são `smart_imob_development` e `smart_imob_test`. Para configurar a conexão ao PostgreSQL, use `PGHOST`, `PGPORT`, `PGUSER` e `PGPASSWORD`. As URLs locais explícitas ignoram uma eventual `DATABASE_URL` herdada do SIS.

## Primeiro gestor

Forneça `SMART_IMOB_MANAGER_EMAIL` e `SMART_IMOB_MANAGER_PASSWORD` ao rodar `bin/rails db:seed`. A senha deve ter pelo menos 12 caracteres. `SMART_IMOB_MANAGER_NAME` é opcional. Apesar do nome legado das variáveis, essa conta é criada com perfil **Administrador**. Passe as credenciais pelo ambiente, sem salvá-las no Git. Repetir o seed com o mesmo e-mail preserva a conta existente. Use o e-mail e a senha configurados para entrar e abra **Usuários** para configurar os perfis e times.

Para provisionar também um corretor por seed, forneça `SMART_IMOB_BROKER_EMAIL` e `SMART_IMOB_BROKER_PASSWORD`. `SMART_IMOB_BROKER_NAME` é opcional. O seed preserva contas existentes com o mesmo e-mail e perfil.

O usuário entra com o e-mail e a senha inicial definidos no cadastro. Contas antigas de gestor são convertidas em administradores pela migração; os corretores e leads existentes são associados ao time inicial Maison. A rota `/up` verifica se a aplicação iniciou.

Consulte o [handoff](Smart_Imob_Handoff.md) para o contexto e as próximas entregas.

## Versões e releases

As releases são preparadas somente após uma integração autorizada à `main`; commits e merges na `develop` não geram versões. O GitHub Actions executa Release Please ao receber alterações em `main` e abre um PR com a versão SemVer e o `CHANGELOG.md`. O incremento segue os commits Angular: `fix` gera patch, `feat` gera minor e `!` ou `BREAKING CHANGE:` gera major. Ao integrar o PR de release, o GitHub cria a tag `vX.Y.Z` e a release correspondente. Tipos como `docs`, `chore`, `ci`, `refactor`, `style`, `test` e `build` não aparecem no changelog.

Para permitir que a automação abra o PR de release, habilite **Settings → Actions → General → Allow GitHub Actions to create and approve pull requests** no repositório. A versão inicial `0.0.0` é uma base de desenvolvimento; a primeira versão publicada será calculada dos commits convencionais que já estiverem na `main` quando você autorizar a primeira integração.

## Carteira comercial

**Administrador** acessa e administra todos os dados, usuários e times. **Supervisor** acessa todas as carteiras e pode cadastrar e movimentar leads, empreendimentos, artigos e times, mas não usuários. **Gerente** acompanha a carteira, relatórios e plantões do seu time e pode atribuir leads a seus corretores e SDRs. **Corretor** trabalha apenas com seus próprios leads e movimentações. **SDR** trabalha com seus próprios leads, registra e prepara oportunidades e pode transferi-las a um corretor ativo do mesmo time; não pode fechar venda. Corretores, SDRs e gerentes precisam pertencer a um time.

Em **Leads**, corretores e SDRs veem suas oportunidades e podem registrar leads com nome, telefone, empreendimento opcional e horário de entrada em Maceió. Os novos leads entram na carteira do usuário que os registrou. Administradores e supervisores podem atribuir no cadastro. O gerente só pode atribuir dentro do próprio time.

Na ficha, registre o primeiro contato, atualize a etapa e agende ou conclua a próxima ação. A carteira tem filtros de retornos de hoje e atrasados. O histórico mostra autor, responsável, horário da movimentação e horário de lançamento.

## Relatórios por corretor

Em **Corretores**, o gestor pode cadastrar e editar nome, e-mail, senha, foto, telefone/WhatsApp, CRECI com estado e data de início do corretor. Telefone, CRECI e data de início são opcionais; número e estado do CRECI devem ser informados juntos. Deixar a nova senha em branco preserva a senha atual; uma troca de senha encerra as sessões já abertas. O perfil do corretor mostra os dados e o histórico de acesso. A área **Relatórios** permite consultar movimentações e etapas de qualquer corretor, inclusive com a conta desativada, e baixar os dados em CSV. **Exportar PDF** gera um resumo gerencial com indicadores, conversão em vendas e gráficos de etapas e plantões do mesmo período. O relatório usa o horário da movimentação em Maceió e o responsável registrado em cada evento, preservando o histórico após reatribuições.

## Plantões, atendimentos e painel

O painel **Desempenho comercial** apresenta indicadores da operação. No perfil de corretor, abra **Plantões** e escolha **In loco** ou **Remoto**. Com um plantão aberto, inicie um atendimento a partir de um lead da sua carteira. Pause, retome e encerre a sessão escolhendo um desfecho. Antes de encerrar o plantão, conclua o atendimento em aberto. O primeiro contato continua sendo registrado na ficha do lead. O gestor pode incluir uma foto opcional ao cadastrar o corretor; ela aparece ao lado do botão **Sair**.

O painel do gestor mostra a presença atual dos corretores com contas ativas. **Hoje**, **Esta semana** e **Este mês** filtram os registros da atividade comercial em horário de Maceió. O painel soma o tempo ativo das sessões encerradas no período, excluindo as pausas. As pendências e a presença mostram a situação atual.

## Empreendimentos e wiki

O gestor pode cadastrar e editar empreendimentos e procedimentos. O catálogo inclui endereço, localização, construtora ou proprietário, tipo, faixa de preço, data prevista ou indicação de entrega e vários links de materiais. Gestores e corretores pesquisam empreendimentos por nome ou localização e procedimentos por título, categoria ou conteúdo. Na ficha do lead, **Vincular empreendimento do catálogo** permite associar, trocar ou remover o vínculo. O interesse em texto livre permanece disponível, inclusive para leads cadastrados antes do catálogo.

O editor visual da wiki permite formatar conteúdo e inserir imagens JPG, PNG, GIF ou WebP e documentos PDF de até 10 MB por arquivo. Imagens aparecem no texto e PDFs ficam disponíveis para download. O acesso aos anexos exige login. Em produção, o armazenamento local precisa de um volume persistente.

## Validação

`bin/rails test` verifica autenticação, cadastro de corretores, carteira, movimentações, plantões, atendimento e indicadores. `bin/rails test:system` percorre o fluxo de corretor no Firefox.


## Identidade visual

Os estilos compartilhados ficam em `app/assets/stylesheets/application.css`. Use as variáveis `--maison-*` para manter a mesma paleta do login. Azul-marinho identifica a marca e as ações principais, dourado destaca a navegação, e superfícies claras organizam o conteúdo. Os títulos usam Georgia e os textos de interface usam a fonte do sistema.

Use `.panel` para agrupar conteúdo, `.action-link` para ações principais de navegação e `.secondary` para botões secundários. O cabeçalho em `app/views/layouts/_navigation.html.erb` usa o logo branco. Para fundos claros, use a versão azul. Mantenha o foco visível e a navegação acessível por teclado.
