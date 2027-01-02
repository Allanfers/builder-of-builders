-- Gerado das definições por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table tb_dns_externo__akamai_dns__base_execucoes (
  `id` varchar(128) not null comment 'Único. Data e hora em UTC mais a capacidade.',
  `capacidade` varchar(64) not null comment 'Nome da capacidade no córtex.',
  `ambiente` varchar(16) not null comment 'Igual ao dos recursos.',
  `escopo` varchar(512) not null comment 'Igual ao dos recursos.',
  `id_raiz` varchar(512) not null comment 'O recurso principal que a execução altera.',
  `solicitante` varchar(80) not null comment 'Quem pediu.',
  `informado_por` varchar(80) comment 'Quem informou o dado de outro time.',
  `trabalho_awx` bigint comment 'Número da execução na plataforma.',
  `inicio` datetime(6) not null comment 'Em UTC.',
  `fim` datetime(6) comment 'Em UTC. Vazio enquanto está em andamento.',
  `resultado` varchar(32) not null check (`resultado` in ('em_andamento', 'aplicado', 'sem_mudanca', 'desfeito', 'recusado', 'interrompido')) comment 'Interrompido é fechado por uma pessoa, quando a execução parou no meio.',
  `motivo` text comment 'Por que foi recusada, desfeita ou não mudou nada.',
  `entradas` json not null comment 'O que foi pedido.',
  `mudancas` json not null comment 'O que muda, item a item.',
  `copia_de_antes` json not null comment 'O recurso inteiro antes da mudança. Gravada antes de mudar.',
  `copia_de_depois` json comment 'O recurso inteiro depois de conferido.',
  `estado_gravado_em` datetime(6) comment 'Quando o resultado entrou nas tabelas de estado.',
  primary key (id),
  index por_raiz (id_raiz),
  trava char(64) as (if(resultado = 'em_andamento', sha2(id_raiz, 256), null)) stored comment 'Impede duas execuções abertas na mesma raiz',
  unique key uma_por_raiz (trava),
  check (solicitante <> '')
) comment 'Cada execução de capacidade, com a cópia de antes. Só aceita uma em andamento por raiz. Terminada, não muda mais.';

create table tb_dns_externo__akamai_dns__base_drift_esperado (
  `tabela` varchar(64) not null comment 'Tabela do recurso.',
  `id_recurso` varchar(512) not null comment 'Recurso ou sub-recurso.',
  `campo` varchar(64) not null comment 'Um dos campos de drift.comparar.',
  `escopo` varchar(512) not null comment 'Igual ao dos recursos.',
  `id_raiz` varchar(512) not null comment 'Igual ao dos recursos.',
  `valor` json comment 'Valor esperado.',
  `execucao` varchar(128) comment 'Execução que definiu o valor. Vazio na carga inicial.',
  `desde` datetime(6) not null comment 'Em UTC.',
  primary key (tabela, id_recurso, campo),
  index por_raiz (id_raiz),
  index por_escopo (escopo)
) comment 'O que deveria existir, campo a campo. Uma execução só muda aqui o que ela mudou no ambiente.';

create table tb_dns_externo__akamai_dns__base_drift_desvios (
  `tabela` varchar(64) not null comment 'Tabela do recurso.',
  `id_recurso` varchar(512) not null comment 'Recurso ou sub-recurso.',
  `escopo` varchar(512) not null comment 'Igual ao dos recursos.',
  `id_raiz` varchar(512) not null comment 'Igual ao dos recursos.',
  `tipo` varchar(32) not null check (`tipo` in ('alterado', 'removido', 'criado_por_fora')) comment 'O que aconteceu.',
  `campo` varchar(64) comment 'Só quando o tipo é alterado.',
  `esperado` json comment 'Valor esperado.',
  `encontrado` json comment 'Valor lido.',
  `visto_em` datetime(6) not null comment 'Em UTC.',
  `resolvido_em` datetime(6) comment 'Em UTC.',
  id bigint auto_increment primary key,
  aberto char(64) as (if(resolvido_em is null, sha2(concat_ws('|', tabela, id_recurso, coalesce(campo, '')), 256), null)) stored comment 'Impede o mesmo desvio aberto duas vezes',
  unique key um_aberto (aberto),
  index por_raiz (id_raiz),
  index por_escopo (escopo)
) comment 'O que está diferente do esperado. Ao ser resolvido, ganha data e continua na tabela.';

create table tb_dns_externo__akamai_dns__base_historico (
  `tabela` varchar(64) not null comment 'Tabela do recurso.',
  `id_recurso` varchar(512) not null comment 'Recurso ou sub-recurso.',
  `id_raiz` varchar(512) not null comment 'Igual ao dos recursos.',
  `acao` varchar(32) not null check (`acao` in ('criado', 'alterado', 'removido', 'voltou', 'apagado')) comment 'O que aconteceu com a linha.',
  `antes` json comment 'Linha antes.',
  `depois` json comment 'Linha depois.',
  `quando` datetime(6) not null comment 'Em UTC.',
  id bigint auto_increment primary key,
  index por_recurso (id_recurso, quando),
  index por_raiz (id_raiz, quando)
) comment 'Toda mudança nas tabelas da tecnologia, gravada por trigger. Não aceita alteração nem exclusão.';

create trigger tb_dns_externo__akamai_dns__base_historico__bu before update on tb_dns_externo__akamai_dns__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita alteração';

create trigger tb_dns_externo__akamai_dns__base_historico__bd before delete on tb_dns_externo__akamai_dns__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita exclusão';

create trigger tb_dns_externo__akamai_dns__base_execucoes__bd before delete on tb_dns_externo__akamai_dns__base_execucoes for each row
  signal sqlstate '45000' set message_text = 'Execução não pode ser apagada';

create trigger tb_dns_externo__akamai_dns__base_execucoes__bu before update on tb_dns_externo__akamai_dns__base_execucoes for each row
  begin if old.resultado <> 'em_andamento' and (not (old.`id` <=> new.`id`) or not (old.`capacidade` <=> new.`capacidade`) or not (old.`ambiente` <=> new.`ambiente`) or not (old.`escopo` <=> new.`escopo`) or not (old.`id_raiz` <=> new.`id_raiz`) or not (old.`solicitante` <=> new.`solicitante`) or not (old.`informado_por` <=> new.`informado_por`) or not (old.`trabalho_awx` <=> new.`trabalho_awx`) or not (old.`inicio` <=> new.`inicio`) or not (old.`fim` <=> new.`fim`) or not (old.`resultado` <=> new.`resultado`) or not (old.`motivo` <=> new.`motivo`) or not (old.`entradas` <=> new.`entradas`) or not (old.`mudancas` <=> new.`mudancas`) or not (old.`copia_de_antes` <=> new.`copia_de_antes`) or not (old.`copia_de_depois` <=> new.`copia_de_depois`)) then signal sqlstate '45000' set message_text = 'Execução terminada não muda mais'; end if; end;

create table tb_dns_externo__akamai_dns (
  `id_recurso` varchar(512) not null comment 'Único. Cada tecnologia diz como montar, em identificacao. Na Azure, é o Resource ID.',
  `dominio` varchar(64) not null comment 'Nome de um domínio existente.',
  `tecnologia` varchar(64) not null comment 'Nome de uma tecnologia existente.',
  `ambiente` varchar(16) not null comment 'Sigla do ambiente, como tst. Cada ambiente tem o próprio banco, com as mesmas tabelas.',
  `escopo` varchar(512) not null comment 'O que uma coleta lê de uma vez, como a assinatura, o projeto ou a conta. Uma coleta só altera linhas do escopo dela.',
  `id_raiz` varchar(512) not null comment 'id_recurso do recurso principal. Limite de uma execução, que só altera linhas da própria raiz.',
  `dono` text not null comment 'Quem responde pelo recurso.',
  `origem` varchar(32) not null check (`origem` in ('configurado', 'aprendido')) comment 'Só o que é configurado pode gerar drift.',
  `coletado_de` text not null comment 'Fonte da coleta, como resource_graph.',
  `visto_por_ultimo` datetime(6) not null comment 'Em UTC. Atualizado a cada coleta em que o recurso aparece.',
  `removido_em` datetime(6) comment 'Em UTC. Preenchido quando o recurso some. A linha nunca é apagada.',
  `status_drift` varchar(32) not null check (`status_drift` in ('sem_drift', 'com_drift', 'nao_avaliado')) comment 'Recurso com origem aprendido fica sempre nao_avaliado.',
  `nome` text not null comment 'Nome da zona. Fonte: edge-dns-api GET /zones/{zone} > zone',
  `tipo` text not null comment 'PRIMARY, SECONDARY ou ALIAS. Fonte: edge-dns-api GET /zones/{zone} > type',
  `servidores_primarios` json comment 'De onde a zona SECONDARY copia. Pode ser um servidor da tecnologia bind. Fonte: edge-dns-api GET /zones/{zone} > masters',
  `zona_alvo` text comment 'Zona copiada, quando ALIAS. Fonte: edge-dns-api GET /zones/{zone} > target',
  `dnssec` boolean comment 'Se a Akamai assina a zona. Fonte: edge-dns-api GET /zones/{zone} > signAndServe',
  `algoritmo_dnssec` text comment 'Algoritmo da assinatura. Fonte: edge-dns-api GET /zones/{zone} > signAndServeAlgorithm',
  `chave_tsig` text comment 'Nome da chave usada na cópia, nunca o segredo. Fonte: edge-dns-api GET /zones/{zone} > tsigKey.name',
  `comentario` text comment 'Texto livre. Fonte: edge-dns-api GET /zones/{zone} > comment',
  `estado` text not null comment 'Situação da zona. Calculado pela plataforma. Fonte: edge-dns-api GET /zones/{zone} > activationState',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_dns_externo__akamai_dns_dela check (dominio = 'dns-externo' and tecnologia = 'akamai-dns'),
  constraint tb_dns_externo__akamai_dns_apr check (origem = 'configurado' or status_drift = 'nao_avaliado')
) comment 'Zonas de DNS autoritativo no Akamai Edge DNS.';
create trigger tb_dns_externo__akamai_dns__ai after insert on tb_dns_externo__akamai_dns for each row
  insert into tb_dns_externo__akamai_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_dns_externo__akamai_dns', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'servidores_primarios', new.`servidores_primarios`, 'zona_alvo', new.`zona_alvo`, 'dnssec', new.`dnssec`, 'algoritmo_dnssec', new.`algoritmo_dnssec`, 'chave_tsig', new.`chave_tsig`, 'comentario', new.`comentario`, 'estado', new.`estado`), utc_timestamp(6));
create trigger tb_dns_externo__akamai_dns__ad after delete on tb_dns_externo__akamai_dns for each row
  insert into tb_dns_externo__akamai_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_dns_externo__akamai_dns', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'servidores_primarios', old.`servidores_primarios`, 'zona_alvo', old.`zona_alvo`, 'dnssec', old.`dnssec`, 'algoritmo_dnssec', old.`algoritmo_dnssec`, 'chave_tsig', old.`chave_tsig`, 'comentario', old.`comentario`, 'estado', old.`estado`), null, utc_timestamp(6));
create trigger tb_dns_externo__akamai_dns__au after update on tb_dns_externo__akamai_dns for each row
  insert into tb_dns_externo__akamai_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_dns_externo__akamai_dns', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'servidores_primarios', old.`servidores_primarios`, 'zona_alvo', old.`zona_alvo`, 'dnssec', old.`dnssec`, 'algoritmo_dnssec', old.`algoritmo_dnssec`, 'chave_tsig', old.`chave_tsig`, 'comentario', old.`comentario`, 'estado', old.`estado`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'servidores_primarios', new.`servidores_primarios`, 'zona_alvo', new.`zona_alvo`, 'dnssec', new.`dnssec`, 'algoritmo_dnssec', new.`algoritmo_dnssec`, 'chave_tsig', new.`chave_tsig`, 'comentario', new.`comentario`, 'estado', new.`estado`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'servidores_primarios', old.`servidores_primarios`, 'zona_alvo', old.`zona_alvo`, 'dnssec', old.`dnssec`, 'algoritmo_dnssec', old.`algoritmo_dnssec`, 'chave_tsig', old.`chave_tsig`, 'comentario', old.`comentario`, 'estado', old.`estado`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'servidores_primarios', new.`servidores_primarios`, 'zona_alvo', new.`zona_alvo`, 'dnssec', new.`dnssec`, 'algoritmo_dnssec', new.`algoritmo_dnssec`, 'chave_tsig', new.`chave_tsig`, 'comentario', new.`comentario`, 'estado', new.`estado`));

create table tb_dns_externo__akamai_dns__rec_conjuntos_de_registros (
  `id_recurso` varchar(512) not null comment 'Único. Cada tecnologia diz como montar, em identificacao. Na Azure, é o Resource ID.',
  `dominio` varchar(64) not null comment 'Nome de um domínio existente.',
  `tecnologia` varchar(64) not null comment 'Nome de uma tecnologia existente.',
  `ambiente` varchar(16) not null comment 'Sigla do ambiente, como tst. Cada ambiente tem o próprio banco, com as mesmas tabelas.',
  `escopo` varchar(512) not null comment 'O que uma coleta lê de uma vez, como a assinatura, o projeto ou a conta. Uma coleta só altera linhas do escopo dela.',
  `id_raiz` varchar(512) not null comment 'id_recurso do recurso principal. Limite de uma execução, que só altera linhas da própria raiz.',
  `dono` text not null comment 'Quem responde pelo recurso.',
  `origem` varchar(32) not null check (`origem` in ('configurado', 'aprendido')) comment 'Só o que é configurado pode gerar drift.',
  `coletado_de` text not null comment 'Fonte da coleta, como resource_graph.',
  `visto_por_ultimo` datetime(6) not null comment 'Em UTC. Atualizado a cada coleta em que o recurso aparece.',
  `removido_em` datetime(6) comment 'Em UTC. Preenchido quando o recurso some. A linha nunca é apagada.',
  `status_drift` varchar(32) not null check (`status_drift` in ('sem_drift', 'com_drift', 'nao_avaliado')) comment 'Recurso com origem aprendido fica sempre nao_avaliado.',
  `id_recurso_pai` varchar(512) not null comment 'id_recurso da tecnologia a que pertence. Se o pai sumir, o sub-recurso é marcado como removido junto.',
  `nome` text not null comment 'Nome completo. Fonte: edge-dns-api GET /zones/{zone}/recordsets > recordsets[].name',
  `tipo` text not null comment 'A, AAAA, AKAMAICDN, CNAME, MX, TXT e outros. Fonte: edge-dns-api GET /zones/{zone}/recordsets > recordsets[].type',
  `ttl` bigint not null comment 'Segundos em cache. Fonte: edge-dns-api GET /zones/{zone}/recordsets > recordsets[].ttl',
  `valores` json not null comment 'Valores, no formato do tipo. Fonte: edge-dns-api GET /zones/{zone}/recordsets > recordsets[].rdata',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_dns_externo__akamai_dns__rec_conjuntos_de_registros_dela check (dominio = 'dns-externo' and tecnologia = 'akamai-dns'),
  constraint tb_dns_externo__akamai_dns__rec_conjuntos_de_registros_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_dns_externo__akamai_dns (id_recurso)
) comment 'Registros de mesmo nome e tipo, gravados juntos';
create trigger tb_dns_externo__akamai_dns__rec_conjuntos_de_registros__ai after insert on tb_dns_externo__akamai_dns__rec_conjuntos_de_registros for each row
  insert into tb_dns_externo__akamai_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_dns_externo__akamai_dns__rec_conjuntos_de_registros', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'ttl', new.`ttl`, 'valores', new.`valores`), utc_timestamp(6));
create trigger tb_dns_externo__akamai_dns__rec_conjuntos_de_registros__ad after delete on tb_dns_externo__akamai_dns__rec_conjuntos_de_registros for each row
  insert into tb_dns_externo__akamai_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_dns_externo__akamai_dns__rec_conjuntos_de_registros', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'ttl', old.`ttl`, 'valores', old.`valores`), null, utc_timestamp(6));
create trigger tb_dns_externo__akamai_dns__rec_conjuntos_de_registros__au after update on tb_dns_externo__akamai_dns__rec_conjuntos_de_registros for each row
  insert into tb_dns_externo__akamai_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_dns_externo__akamai_dns__rec_conjuntos_de_registros', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'ttl', old.`ttl`, 'valores', old.`valores`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'ttl', new.`ttl`, 'valores', new.`valores`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'ttl', old.`ttl`, 'valores', old.`valores`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'ttl', new.`ttl`, 'valores', new.`valores`));
