-- Gerado das definições por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table tb_azure__azure_dns__base_execucoes (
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

create table tb_azure__azure_dns__base_drift_esperado (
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

create table tb_azure__azure_dns__base_drift_desvios (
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

create table tb_azure__azure_dns__base_historico (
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

create trigger tb_azure__azure_dns__base_historico__bu before update on tb_azure__azure_dns__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita alteração';

create trigger tb_azure__azure_dns__base_historico__bd before delete on tb_azure__azure_dns__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita exclusão';

create trigger tb_azure__azure_dns__base_execucoes__bd before delete on tb_azure__azure_dns__base_execucoes for each row
  signal sqlstate '45000' set message_text = 'Execução não pode ser apagada';

create trigger tb_azure__azure_dns__base_execucoes__bu before update on tb_azure__azure_dns__base_execucoes for each row
  begin if old.resultado <> 'em_andamento' and (not (old.`id` <=> new.`id`) or not (old.`capacidade` <=> new.`capacidade`) or not (old.`ambiente` <=> new.`ambiente`) or not (old.`escopo` <=> new.`escopo`) or not (old.`id_raiz` <=> new.`id_raiz`) or not (old.`solicitante` <=> new.`solicitante`) or not (old.`informado_por` <=> new.`informado_por`) or not (old.`trabalho_awx` <=> new.`trabalho_awx`) or not (old.`inicio` <=> new.`inicio`) or not (old.`fim` <=> new.`fim`) or not (old.`resultado` <=> new.`resultado`) or not (old.`motivo` <=> new.`motivo`) or not (old.`entradas` <=> new.`entradas`) or not (old.`mudancas` <=> new.`mudancas`) or not (old.`copia_de_antes` <=> new.`copia_de_antes`) or not (old.`copia_de_depois` <=> new.`copia_de_depois`)) then signal sqlstate '45000' set message_text = 'Execução terminada não muda mais'; end if; end;

create table tb_azure__azure_dns (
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
  `nome` text not null comment 'Nome da zona, como exemplo.com.br. Fonte: api-rest name',
  `tags` json not null comment 'Tags do recurso. Fonte: api-rest tags',
  `tipo_de_zona` text not null comment 'Public. Private é o formato antigo e não é usado aqui. Fonte: api-rest properties.zoneType',
  `servidores_de_nome` json comment 'Servidores que respondem pela zona. Calculado pela plataforma. Fonte: api-rest properties.nameServers',
  `quantidade_de_conjuntos` bigint comment 'Conjuntos de registros na zona. Calculado pela plataforma. Fonte: api-rest properties.numberOfRecordSets',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__azure_dns_dela check (dominio = 'azure' and tecnologia = 'azure-dns'),
  constraint tb_azure__azure_dns_apr check (origem = 'configurado' or status_drift = 'nao_avaliado')
) comment 'Zonas de DNS público hospedadas na Azure. Zona privada é outra tecnologia (dns-zona-privada).';
create trigger tb_azure__azure_dns__ai after insert on tb_azure__azure_dns for each row
  insert into tb_azure__azure_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__azure_dns', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'tags', new.`tags`, 'tipo_de_zona', new.`tipo_de_zona`, 'servidores_de_nome', new.`servidores_de_nome`, 'quantidade_de_conjuntos', new.`quantidade_de_conjuntos`), utc_timestamp(6));
create trigger tb_azure__azure_dns__ad after delete on tb_azure__azure_dns for each row
  insert into tb_azure__azure_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__azure_dns', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'tags', old.`tags`, 'tipo_de_zona', old.`tipo_de_zona`, 'servidores_de_nome', old.`servidores_de_nome`, 'quantidade_de_conjuntos', old.`quantidade_de_conjuntos`), null, utc_timestamp(6));
create trigger tb_azure__azure_dns__au after update on tb_azure__azure_dns for each row
  insert into tb_azure__azure_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__azure_dns', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'tags', old.`tags`, 'tipo_de_zona', old.`tipo_de_zona`, 'servidores_de_nome', old.`servidores_de_nome`, 'quantidade_de_conjuntos', old.`quantidade_de_conjuntos`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'tags', new.`tags`, 'tipo_de_zona', new.`tipo_de_zona`, 'servidores_de_nome', new.`servidores_de_nome`, 'quantidade_de_conjuntos', new.`quantidade_de_conjuntos`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'tags', old.`tags`, 'tipo_de_zona', old.`tipo_de_zona`, 'servidores_de_nome', old.`servidores_de_nome`, 'quantidade_de_conjuntos', old.`quantidade_de_conjuntos`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'tags', new.`tags`, 'tipo_de_zona', new.`tipo_de_zona`, 'servidores_de_nome', new.`servidores_de_nome`, 'quantidade_de_conjuntos', new.`quantidade_de_conjuntos`));

create table tb_azure__azure_dns__rec_conjuntos_de_registros (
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
  `nome` text not null comment 'Nome relativo à zona. @ é a própria zona. Fonte: api-rest RecordSet.name',
  `tipo` text not null comment 'A, AAAA, CAA, CNAME, MX, NS, PTR, SOA, SRV ou TXT. Fonte: api-rest RecordSet.type',
  `ttl` bigint not null comment 'Segundos que a resposta fica em cache. Fonte: api-rest RecordSet.properties.TTL',
  `enderecos_ipv4` json comment 'Valores do tipo A. Fonte: api-rest RecordSet.properties.ARecords',
  `enderecos_ipv6` json comment 'Valores do tipo AAAA. Fonte: api-rest RecordSet.properties.AAAARecords',
  `nome_canonico` json comment 'Valor do tipo CNAME. Fonte: api-rest RecordSet.properties.CNAMERecord',
  `servidores_de_email` json comment 'Valores do tipo MX. Fonte: api-rest RecordSet.properties.MXRecords',
  `delegacoes` json comment 'Valores do tipo NS. Fonte: api-rest RecordSet.properties.NSRecords',
  `textos` json comment 'Valores do tipo TXT. Fonte: api-rest RecordSet.properties.TXTRecords',
  `servicos` json comment 'Valores do tipo SRV. Fonte: api-rest RecordSet.properties.SRVRecords',
  `autoridades_certificadoras` json comment 'Valores do tipo CAA. Fonte: api-rest RecordSet.properties.caaRecords',
  `recurso_alvo` text comment 'Recurso da Azure que o registro acompanha, como um ip-publico. Fonte: api-rest RecordSet.properties.targetResource',
  `metadados` json comment 'Pares de chave e valor do conjunto. Fonte: api-rest RecordSet.properties.metadata',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__azure_dns__rec_conjuntos_de_registros_dela check (dominio = 'azure' and tecnologia = 'azure-dns'),
  constraint tb_azure__azure_dns__rec_conjuntos_de_registros_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__azure_dns (id_recurso)
) comment 'Registros de mesmo nome e tipo, gravados juntos';
create trigger tb_azure__azure_dns__rec_conjuntos_de_registros__ai after insert on tb_azure__azure_dns__rec_conjuntos_de_registros for each row
  insert into tb_azure__azure_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__azure_dns__rec_conjuntos_de_registros', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'ttl', new.`ttl`, 'enderecos_ipv4', new.`enderecos_ipv4`, 'enderecos_ipv6', new.`enderecos_ipv6`, 'nome_canonico', new.`nome_canonico`, 'servidores_de_email', new.`servidores_de_email`, 'delegacoes', new.`delegacoes`, 'textos', new.`textos`, 'servicos', new.`servicos`, 'autoridades_certificadoras', new.`autoridades_certificadoras`, 'recurso_alvo', new.`recurso_alvo`, 'metadados', new.`metadados`), utc_timestamp(6));
create trigger tb_azure__azure_dns__rec_conjuntos_de_registros__ad after delete on tb_azure__azure_dns__rec_conjuntos_de_registros for each row
  insert into tb_azure__azure_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__azure_dns__rec_conjuntos_de_registros', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'ttl', old.`ttl`, 'enderecos_ipv4', old.`enderecos_ipv4`, 'enderecos_ipv6', old.`enderecos_ipv6`, 'nome_canonico', old.`nome_canonico`, 'servidores_de_email', old.`servidores_de_email`, 'delegacoes', old.`delegacoes`, 'textos', old.`textos`, 'servicos', old.`servicos`, 'autoridades_certificadoras', old.`autoridades_certificadoras`, 'recurso_alvo', old.`recurso_alvo`, 'metadados', old.`metadados`), null, utc_timestamp(6));
create trigger tb_azure__azure_dns__rec_conjuntos_de_registros__au after update on tb_azure__azure_dns__rec_conjuntos_de_registros for each row
  insert into tb_azure__azure_dns__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__azure_dns__rec_conjuntos_de_registros', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'ttl', old.`ttl`, 'enderecos_ipv4', old.`enderecos_ipv4`, 'enderecos_ipv6', old.`enderecos_ipv6`, 'nome_canonico', old.`nome_canonico`, 'servidores_de_email', old.`servidores_de_email`, 'delegacoes', old.`delegacoes`, 'textos', old.`textos`, 'servicos', old.`servicos`, 'autoridades_certificadoras', old.`autoridades_certificadoras`, 'recurso_alvo', old.`recurso_alvo`, 'metadados', old.`metadados`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'ttl', new.`ttl`, 'enderecos_ipv4', new.`enderecos_ipv4`, 'enderecos_ipv6', new.`enderecos_ipv6`, 'nome_canonico', new.`nome_canonico`, 'servidores_de_email', new.`servidores_de_email`, 'delegacoes', new.`delegacoes`, 'textos', new.`textos`, 'servicos', new.`servicos`, 'autoridades_certificadoras', new.`autoridades_certificadoras`, 'recurso_alvo', new.`recurso_alvo`, 'metadados', new.`metadados`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'ttl', old.`ttl`, 'enderecos_ipv4', old.`enderecos_ipv4`, 'enderecos_ipv6', old.`enderecos_ipv6`, 'nome_canonico', old.`nome_canonico`, 'servidores_de_email', old.`servidores_de_email`, 'delegacoes', old.`delegacoes`, 'textos', old.`textos`, 'servicos', old.`servicos`, 'autoridades_certificadoras', old.`autoridades_certificadoras`, 'recurso_alvo', old.`recurso_alvo`, 'metadados', old.`metadados`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'ttl', new.`ttl`, 'enderecos_ipv4', new.`enderecos_ipv4`, 'enderecos_ipv6', new.`enderecos_ipv6`, 'nome_canonico', new.`nome_canonico`, 'servidores_de_email', new.`servidores_de_email`, 'delegacoes', new.`delegacoes`, 'textos', new.`textos`, 'servicos', new.`servicos`, 'autoridades_certificadoras', new.`autoridades_certificadoras`, 'recurso_alvo', new.`recurso_alvo`, 'metadados', new.`metadados`));
