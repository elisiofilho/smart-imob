# Smart Imob — contexto para o Codex

## Como usar este arquivo

Cole o conteúdo na primeira sessão do Codex CLI aberta no diretório do Smart Imob ou coloque o arquivo na raiz do projeto e peça ao Codex para lê-lo. O objetivo inicial é preparar uma base Rails reproduzível e versionada. A ordem abaixo organiza as próximas entregas.

## Produto e escopo

- **Nome do produto** · Smart Imob. Nome da pasta e do repositório · `smart-imob`.
- **Objetivo** · Acompanhar a operação comercial da imobiliária Maison e facilitar o trabalho dos corretores.
- **BotConversa** · A entrada, a distribuição e a conversa com o cliente acontecem no BotConversa. O corretor faz os registros comerciais manualmente no Smart Imob. A versão nova começa sem webhook, sem consulta periódica à API e sem dependência do Cloudflare Tunnel.
- **Perfis** · Administrador acessa e administra tudo. Supervisor acessa todas as carteiras e pode cadastrar e movimentar leads, empreendimentos, wiki e times, mas não usuários. Gerente acompanha a carteira, relatórios e plantões do seu time e pode atribuir leads dentro dele. Corretor trabalha na própria carteira e pode registrar movimentações. SDR trabalha e prepara seus leads, mas não fecha vendas; pode transferir um lead a corretor ativo do mesmo time. Gerentes, corretores e SDRs pertencem a um time.
- **Prioridades** · Carteira de leads e próximas ações, plantões e dashboard, catálogo de empreendimentos e wiki. Construtoras e parceiros ficam para uma etapa futura.
- **Protótipo** · SIS Imobiliária v1.6.1 é a referência funcional e visual. Smart Imob é um projeto novo. Preserve o código e o banco do protótipo. Uma migração de dados antigos será avaliada separadamente.

## 0. Criar e validar a base

1. Usar Rails 8 e PostgreSQL no Mac. Ruby 3.4.1 e Rails 8.0.5.2 foram usados no protótipo. Conferir as versões disponíveis antes de fixar a nova combinação.
2. Se a pasta ainda não existir, executar `rails new smart-imob --database=postgresql` a partir da pasta de projetos. Se um projeto Rails já existir na pasta atual, inspecioná-lo antes de gerar ou sobrescrever arquivos.
3. Conferir o Git local e preparar bancos próprios de desenvolvimento e teste. Cuidar para que uma `DATABASE_URL` herdada do SIS antigo não aponte a aplicação nova para o banco anterior.
4. Subir o Rails, verificar a rota de saúde e confirmar que o teste básico roda. Registrar no README os comandos e as dependências que realmente funcionaram.
5. Preparar `AGENTS.md` com regras de trabalho e `docs/produto.md` com as regras abaixo. Registrar a base em Git após revisar o diff. A ideia é usar um repositório privado no GitHub quando o remoto estiver configurado.

### Práticas para o Codex

- Trabalhar na pasta local pelo Codex CLI ou pelo terminal do VS Code. Usar uma branch por tarefa, revisar o diff e validar os fluxos reais no navegador antes de integrar à `main`.
- Manter a interface em português do Brasil e usar `America/Maceio` nas datas operacionais e nos filtros.
- Verificar permissões no servidor, inclusive para requisições diretas. Usar dados fictícios em testes. Manter chaves, senhas, arquivos `.env`, dumps e dados de clientes fora do Git.
- Registrar o que foi efetivamente testado. Usar a documentação do repositório para manter decisões e critérios de aceite acessíveis às próximas sessões.

## 1. Primeira entrega · Carteira comercial

### Acesso e registro

- **Gestor** · Cadastra corretores, vê a carteira da equipe e pode atribuir ou reatribuir oportunidades.
- **Corretor** · Registra leads manualmente. Novos registros feitos por ele entram na sua própria carteira. Ele consulta e movimenta suas oportunidades.
- **Lead** · Começa com nome, telefone e empreendimento de interesse quando conhecido. Registrar data de entrada, horário em que foi lançado e responsável. A ficha deve mostrar a etapa atual e o histórico.

### Etapas, eventos e próxima ação

As etapas do protótipo são Aguardando contato, Em conversa, Documentação enviada, Visita agendada, Visita realizada, Proposta enviada, Em negociação, Venda fechada e Perdido. O primeiro contato humano é um evento próprio. Atribuir o lead, iniciar uma sessão ou mudar a etapa não marca automaticamente o primeiro contato.

Cada movimentação deve registrar autor, responsável quando aplicável e horário. Para lançamento tardio, permitir informar quando aconteceu, mantendo o horário em que foi lançado.

A **Próxima ação** é escolhida de uma lista e tem uma data. Opções já usadas no protótipo:

- Fazer primeiro contato
- Retomar contato
- Enviar informações do empreendimento
- Agendar visita
- Confirmar visita
- Solicitar documentação
- Enviar proposta
- Acompanhar proposta

Exibir retornos de hoje e atrasados e permitir concluir uma ação agendada. Validar a lista de opções também no servidor. Na ficha, destacar etapa, responsável e próxima ação. No celular, os formulários devem caber em uma coluna sem rolagem horizontal.

**Aceite** · Entrar como corretor, cadastrar um lead, registrar o primeiro contato, mudar a etapa, agendar e concluir um retorno. O gestor deve enxergar a mudança. Outro corretor fica restrito à própria carteira.

## 2. Plantões, atendimentos e dashboard

### Plantões e sessões

- Ao iniciar um plantão, o corretor escolhe **In loco** ou **Remoto**. Registrar início e encerramento.
- No painel do gestor, **Corretores em plantão agora** conta contas habilitadas com plantão aberto. Exibir nomes, tipo e horário de início, além de quem encerrou hoje ou está sem registro. A falta de registro de plantão não comprova ausência.
- Uma sessão de atendimento é vinculada a um lead e a quem atendeu. O fluxo do protótipo permite iniciar, pausar, retomar e encerrar a sessão com um desfecho selecionável. O tempo ativo exclui pausas. Encerrar sessão é independente de fechar uma venda.
- A regra usada no protótipo é um plantão aberto por corretor e uma sessão em aberto por plantão. O corretor encerra a sessão antes de encerrar o plantão. Na reescrita, garantir consistência caso duas requisições tentem abrir plantões ou sessões ao mesmo tempo.

### Indicadores iniciais

| Indicador | Base de cálculo |
|---|---|
| Leads registrados no Smart Imob | Cadastros manuais no período. Um lead recebido no BotConversa e ainda não lançado fica fora desse total. |
| Primeiros contatos, visitas, propostas e vendas | Eventos registrados por corretor no período. No protótipo, uma oportunidade conta uma vez por tipo de marco e por corretor no período. |
| Retornos de hoje e atrasados | Oportunidades abertas com próxima ação pendente e data igual ou anterior a hoje. |
| De dias anteriores sem resposta registrada | Oportunidades abertas recebidas antes de hoje no horário de Maceió e sem primeiro contato registrado. |
| Corretores em plantão agora | Contagem atual de contas habilitadas com plantão aberto. O filtro de período não altera esse indicador. |
| Sessões e tempo ativo | Mostrar sessões iniciadas, encerradas e em aberto. Identificar no painel a base do total de tempo para evitar confundir duração do plantão com tempo ativo de atendimento. |

Usar filtros **Hoje**, **Esta semana** e **Este mês**. Sempre que possível, vincular um indicador à lista de leads ou eventos que formam o número. O dashboard do BotConversa continua sendo a referência para os números que existem apenas naquele canal. A API pública consultada expõe contatos, mas não o relatório de novas entradas por período.

**Aceite** · Abrir plantões com dois corretores, um em cada tipo, e verificar a contagem e a lista do gestor. Encerrar um deles e conferir a saída do total ativo. Validar filtros, pendências antigas e tempo de sessão com uma pausa.

## 3. Catálogo e wiki

- **Empreendimentos** · Gestor cadastra e edita. Corretores consultam e pesquisam por nome ou localização. Informações prioritárias: localização, tipologias, faixa de preço, previsão de entrega, observações comerciais, materiais de venda e data de atualização. Permitir vincular um item do catálogo ao lead.
- **Wiki** · Gestor cadastra e edita procedimentos. Corretores buscam por título, categoria ou conteúdo. Exemplos de procedimentos a cadastrar: agendar visita, apresentar proposta, solicitar documentos e registrar uma venda.

**Aceite** · Cadastrar um empreendimento, localizá-lo e vinculá-lo a um lead. Cadastrar um procedimento e encontrá-lo pelo conteúdo usando uma conta de corretor.

## Histórico que explica as decisões

1. O webhook foi testado no SIS com o BotConversa. Os testes retornaram `received`, repetiram o mesmo ID no reenvio e confirmaram `assigned` com a chave de um corretor.
2. A fila integrada da v1.5.0 funcionou como protótipo. Depois foi decidido deixar toda a conversa e a distribuição no BotConversa e concentrar o Smart Imob no controle comercial.
3. A v1.6.0 do SIS introduziu registro manual, presença por plantão, catálogo e wiki. A v1.6.1 reorganizou a ficha e substituiu a digitação livre da próxima ação por opções. A v1.6.1 serve como referência, com validação visual em execução ainda pendente na entrega original.

## Primeiro pedido para a nova sessão

> Leia este arquivo como contexto do Smart Imob. Nesta sessão, execute apenas a etapa 0. Inspecione a pasta atual e o estado do Git, valide a base Rails com PostgreSQL próprio, configure a documentação inicial e revise o diff antes do primeiro commit. Registre os comandos que funcionaram e o que ficou pendente. Deixe a primeira entrega funcional para uma tarefa separada.
