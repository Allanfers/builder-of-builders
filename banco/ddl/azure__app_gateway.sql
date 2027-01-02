-- Gerado das definições por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table tb_azure__app_gateway__base_execucoes (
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

create table tb_azure__app_gateway__base_drift_esperado (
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

create table tb_azure__app_gateway__base_drift_desvios (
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

create table tb_azure__app_gateway__base_historico (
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

create trigger tb_azure__app_gateway__base_historico__bu before update on tb_azure__app_gateway__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita alteração';

create trigger tb_azure__app_gateway__base_historico__bd before delete on tb_azure__app_gateway__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita exclusão';

create trigger tb_azure__app_gateway__base_execucoes__bd before delete on tb_azure__app_gateway__base_execucoes for each row
  signal sqlstate '45000' set message_text = 'Execução não pode ser apagada';

create trigger tb_azure__app_gateway__base_execucoes__bu before update on tb_azure__app_gateway__base_execucoes for each row
  begin if old.resultado <> 'em_andamento' and (not (old.`id` <=> new.`id`) or not (old.`capacidade` <=> new.`capacidade`) or not (old.`ambiente` <=> new.`ambiente`) or not (old.`escopo` <=> new.`escopo`) or not (old.`id_raiz` <=> new.`id_raiz`) or not (old.`solicitante` <=> new.`solicitante`) or not (old.`informado_por` <=> new.`informado_por`) or not (old.`trabalho_awx` <=> new.`trabalho_awx`) or not (old.`inicio` <=> new.`inicio`) or not (old.`fim` <=> new.`fim`) or not (old.`resultado` <=> new.`resultado`) or not (old.`motivo` <=> new.`motivo`) or not (old.`entradas` <=> new.`entradas`) or not (old.`mudancas` <=> new.`mudancas`) or not (old.`copia_de_antes` <=> new.`copia_de_antes`) or not (old.`copia_de_depois` <=> new.`copia_de_depois`)) then signal sqlstate '45000' set message_text = 'Execução terminada não muda mais'; end if; end;

create table tb_azure__app_gateway (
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
  `nome` text not null comment 'Nome do gateway. Fonte: api-rest name',
  `sku` text not null comment 'Modelo contratado. Fonte: api-rest properties.sku.name',
  `localizacao` text not null comment 'Região da Azure. Fonte: api-rest location',
  `zonas` json comment 'Zonas de disponibilidade. Só podem ser escolhidas na criação. Fonte: api-rest zones',
  `tags` json not null comment 'Tags do recurso. Fonte: api-rest tags',
  `escala_minima` bigint comment 'Capacidade mínima do autoscaling. Fonte: api-rest properties.autoscaleConfiguration.minCapacity',
  `escala_maxima` bigint comment 'Capacidade máxima do autoscaling. Fonte: api-rest properties.autoscaleConfiguration.maxCapacity',
  `politica_tls` text comment 'Política predefinida de versões e cifras. Fonte: api-rest properties.sslPolicy.policyName',
  `politica_waf` text comment 'Política de WAF do gateway. Pertence a outro time (waf-policy). Fonte: api-rest properties.firewallPolicy',
  `http2` boolean comment 'HTTP/2 ligado. Fonte: api-rest properties.enableHttp2',
  `estado_operacional` text comment 'Running ou Stopped. Calculado pela plataforma. Fonte: api-rest properties.operationalState',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway_apr check (origem = 'configurado' or status_drift = 'nao_avaliado')
) comment 'Balanceador de aplicação da Azure, com roteamento por host e caminho.';
create trigger tb_azure__app_gateway__ai after insert on tb_azure__app_gateway for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'sku', new.`sku`, 'localizacao', new.`localizacao`, 'zonas', new.`zonas`, 'tags', new.`tags`, 'escala_minima', new.`escala_minima`, 'escala_maxima', new.`escala_maxima`, 'politica_tls', new.`politica_tls`, 'politica_waf', new.`politica_waf`, 'http2', new.`http2`, 'estado_operacional', new.`estado_operacional`), utc_timestamp(6));
create trigger tb_azure__app_gateway__ad after delete on tb_azure__app_gateway for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'sku', old.`sku`, 'localizacao', old.`localizacao`, 'zonas', old.`zonas`, 'tags', old.`tags`, 'escala_minima', old.`escala_minima`, 'escala_maxima', old.`escala_maxima`, 'politica_tls', old.`politica_tls`, 'politica_waf', old.`politica_waf`, 'http2', old.`http2`, 'estado_operacional', old.`estado_operacional`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__au after update on tb_azure__app_gateway for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'sku', old.`sku`, 'localizacao', old.`localizacao`, 'zonas', old.`zonas`, 'tags', old.`tags`, 'escala_minima', old.`escala_minima`, 'escala_maxima', old.`escala_maxima`, 'politica_tls', old.`politica_tls`, 'politica_waf', old.`politica_waf`, 'http2', old.`http2`, 'estado_operacional', old.`estado_operacional`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'sku', new.`sku`, 'localizacao', new.`localizacao`, 'zonas', new.`zonas`, 'tags', new.`tags`, 'escala_minima', new.`escala_minima`, 'escala_maxima', new.`escala_maxima`, 'politica_tls', new.`politica_tls`, 'politica_waf', new.`politica_waf`, 'http2', new.`http2`, 'estado_operacional', new.`estado_operacional`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'sku', old.`sku`, 'localizacao', old.`localizacao`, 'zonas', old.`zonas`, 'tags', old.`tags`, 'escala_minima', old.`escala_minima`, 'escala_maxima', old.`escala_maxima`, 'politica_tls', old.`politica_tls`, 'politica_waf', old.`politica_waf`, 'http2', old.`http2`, 'estado_operacional', old.`estado_operacional`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'sku', new.`sku`, 'localizacao', new.`localizacao`, 'zonas', new.`zonas`, 'tags', new.`tags`, 'escala_minima', new.`escala_minima`, 'escala_maxima', new.`escala_maxima`, 'politica_tls', new.`politica_tls`, 'politica_waf', new.`politica_waf`, 'http2', new.`http2`, 'estado_operacional', new.`estado_operacional`));

create table tb_azure__app_gateway__rec_listeners (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.httpListeners[].name',
  `hosts` json comment 'Nomes atendidos. Fonte: api-rest properties.httpListeners[].properties.hostNames',
  `protocolo` text not null comment 'Http ou Https. Fonte: api-rest properties.httpListeners[].properties.protocol',
  `porta` text not null comment 'Porta de entrada. Fonte: api-rest properties.httpListeners[].properties.frontendPort',
  `certificado` text comment 'Certificado usado, quando Https. Fonte: api-rest properties.httpListeners[].properties.sslCertificate',
  `ip_de_entrada` text not null comment 'IP em que o listener atende. Fonte: api-rest properties.httpListeners[].properties.frontendIPConfiguration',
  `politica_waf` text comment 'Política de WAF só deste endereço. Pertence a outro time (waf-policy). Fonte: api-rest properties.httpListeners[].properties.firewallPolicy',
  `paginas_de_erro` json comment 'Código HTTP e endereço da página de erro. Fonte: api-rest properties.httpListeners[].properties.customErrorConfigurations',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_listeners_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_listeners_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Ponto de entrada: host, porta e protocolo';
create trigger tb_azure__app_gateway__rec_listeners__ai after insert on tb_azure__app_gateway__rec_listeners for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_listeners', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'hosts', new.`hosts`, 'protocolo', new.`protocolo`, 'porta', new.`porta`, 'certificado', new.`certificado`, 'ip_de_entrada', new.`ip_de_entrada`, 'politica_waf', new.`politica_waf`, 'paginas_de_erro', new.`paginas_de_erro`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_listeners__ad after delete on tb_azure__app_gateway__rec_listeners for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_listeners', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'hosts', old.`hosts`, 'protocolo', old.`protocolo`, 'porta', old.`porta`, 'certificado', old.`certificado`, 'ip_de_entrada', old.`ip_de_entrada`, 'politica_waf', old.`politica_waf`, 'paginas_de_erro', old.`paginas_de_erro`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_listeners__au after update on tb_azure__app_gateway__rec_listeners for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_listeners', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'hosts', old.`hosts`, 'protocolo', old.`protocolo`, 'porta', old.`porta`, 'certificado', old.`certificado`, 'ip_de_entrada', old.`ip_de_entrada`, 'politica_waf', old.`politica_waf`, 'paginas_de_erro', old.`paginas_de_erro`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'hosts', new.`hosts`, 'protocolo', new.`protocolo`, 'porta', new.`porta`, 'certificado', new.`certificado`, 'ip_de_entrada', new.`ip_de_entrada`, 'politica_waf', new.`politica_waf`, 'paginas_de_erro', new.`paginas_de_erro`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'hosts', old.`hosts`, 'protocolo', old.`protocolo`, 'porta', old.`porta`, 'certificado', old.`certificado`, 'ip_de_entrada', old.`ip_de_entrada`, 'politica_waf', old.`politica_waf`, 'paginas_de_erro', old.`paginas_de_erro`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'hosts', new.`hosts`, 'protocolo', new.`protocolo`, 'porta', new.`porta`, 'certificado', new.`certificado`, 'ip_de_entrada', new.`ip_de_entrada`, 'politica_waf', new.`politica_waf`, 'paginas_de_erro', new.`paginas_de_erro`));

create table tb_azure__app_gateway__rec_regras (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.requestRoutingRules[].name',
  `prioridade` bigint not null comment 'Ordem de avaliação. Fonte: api-rest properties.requestRoutingRules[].properties.priority',
  `tipo` text not null comment 'Básica ou por caminho. Fonte: api-rest properties.requestRoutingRules[].properties.ruleType',
  `listener` text not null comment 'Listener de origem. Fonte: api-rest properties.requestRoutingRules[].properties.httpListener',
  `backend_pool` text comment 'Destino. Fonte: api-rest properties.requestRoutingRules[].properties.backendAddressPool',
  `configuracao_http` text comment 'Como falar com o destino. Fonte: api-rest properties.requestRoutingRules[].properties.backendHttpSettings',
  `mapa_de_caminhos` text comment 'Usado quando a regra é por caminho. Fonte: api-rest properties.requestRoutingRules[].properties.urlPathMap',
  `redirecionamento` text comment 'Usado quando a regra leva para outro endereço. Fonte: api-rest properties.requestRoutingRules[].properties.redirectConfiguration',
  `conjunto_de_reescrita` text comment 'Reescritas aplicadas na passagem. Fonte: api-rest properties.requestRoutingRules[].properties.rewriteRuleSet',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_regras_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_regras_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Liga um listener a um destino';
create trigger tb_azure__app_gateway__rec_regras__ai after insert on tb_azure__app_gateway__rec_regras for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_regras', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'prioridade', new.`prioridade`, 'tipo', new.`tipo`, 'listener', new.`listener`, 'backend_pool', new.`backend_pool`, 'configuracao_http', new.`configuracao_http`, 'mapa_de_caminhos', new.`mapa_de_caminhos`, 'redirecionamento', new.`redirecionamento`, 'conjunto_de_reescrita', new.`conjunto_de_reescrita`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_regras__ad after delete on tb_azure__app_gateway__rec_regras for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_regras', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'prioridade', old.`prioridade`, 'tipo', old.`tipo`, 'listener', old.`listener`, 'backend_pool', old.`backend_pool`, 'configuracao_http', old.`configuracao_http`, 'mapa_de_caminhos', old.`mapa_de_caminhos`, 'redirecionamento', old.`redirecionamento`, 'conjunto_de_reescrita', old.`conjunto_de_reescrita`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_regras__au after update on tb_azure__app_gateway__rec_regras for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_regras', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'prioridade', old.`prioridade`, 'tipo', old.`tipo`, 'listener', old.`listener`, 'backend_pool', old.`backend_pool`, 'configuracao_http', old.`configuracao_http`, 'mapa_de_caminhos', old.`mapa_de_caminhos`, 'redirecionamento', old.`redirecionamento`, 'conjunto_de_reescrita', old.`conjunto_de_reescrita`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'prioridade', new.`prioridade`, 'tipo', new.`tipo`, 'listener', new.`listener`, 'backend_pool', new.`backend_pool`, 'configuracao_http', new.`configuracao_http`, 'mapa_de_caminhos', new.`mapa_de_caminhos`, 'redirecionamento', new.`redirecionamento`, 'conjunto_de_reescrita', new.`conjunto_de_reescrita`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'prioridade', old.`prioridade`, 'tipo', old.`tipo`, 'listener', old.`listener`, 'backend_pool', old.`backend_pool`, 'configuracao_http', old.`configuracao_http`, 'mapa_de_caminhos', old.`mapa_de_caminhos`, 'redirecionamento', old.`redirecionamento`, 'conjunto_de_reescrita', old.`conjunto_de_reescrita`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'prioridade', new.`prioridade`, 'tipo', new.`tipo`, 'listener', new.`listener`, 'backend_pool', new.`backend_pool`, 'configuracao_http', new.`configuracao_http`, 'mapa_de_caminhos', new.`mapa_de_caminhos`, 'redirecionamento', new.`redirecionamento`, 'conjunto_de_reescrita', new.`conjunto_de_reescrita`));

create table tb_azure__app_gateway__rec_backend_pools (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.backendAddressPools[].name',
  `enderecos` json not null comment 'IPs ou nomes de destino. Fonte: api-rest properties.backendAddressPools[].properties.backendAddresses',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_backend_pools_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_backend_pools_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Grupo de servidores de destino';
create trigger tb_azure__app_gateway__rec_backend_pools__ai after insert on tb_azure__app_gateway__rec_backend_pools for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_backend_pools', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'enderecos', new.`enderecos`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_backend_pools__ad after delete on tb_azure__app_gateway__rec_backend_pools for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_backend_pools', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'enderecos', old.`enderecos`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_backend_pools__au after update on tb_azure__app_gateway__rec_backend_pools for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_backend_pools', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'enderecos', old.`enderecos`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'enderecos', new.`enderecos`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'enderecos', old.`enderecos`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'enderecos', new.`enderecos`));

create table tb_azure__app_gateway__rec_configuracoes_http (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.backendHttpSettingsCollection[].name',
  `porta` bigint not null comment 'Porta do serviço no destino. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.port',
  `protocolo` text not null comment 'Http ou Https. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.protocol',
  `probe` text comment 'Checagem de saúde associada. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.probe',
  `tempo_limite` bigint comment 'Segundos de espera pela resposta do destino. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.requestTimeout',
  `afinidade` text comment 'Afinidade por cookie: Enabled ou Disabled. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.cookieBasedAffinity',
  `drenagem` json comment 'Se a drenagem de conexões está ligada e por quantos segundos. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.connectionDraining',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_configuracoes_http_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_configuracoes_http_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Porta e protocolo usados com o destino';
create trigger tb_azure__app_gateway__rec_configuracoes_http__ai after insert on tb_azure__app_gateway__rec_configuracoes_http for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_configuracoes_http', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'porta', new.`porta`, 'protocolo', new.`protocolo`, 'probe', new.`probe`, 'tempo_limite', new.`tempo_limite`, 'afinidade', new.`afinidade`, 'drenagem', new.`drenagem`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_configuracoes_http__ad after delete on tb_azure__app_gateway__rec_configuracoes_http for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_configuracoes_http', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'porta', old.`porta`, 'protocolo', old.`protocolo`, 'probe', old.`probe`, 'tempo_limite', old.`tempo_limite`, 'afinidade', old.`afinidade`, 'drenagem', old.`drenagem`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_configuracoes_http__au after update on tb_azure__app_gateway__rec_configuracoes_http for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_configuracoes_http', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'porta', old.`porta`, 'protocolo', old.`protocolo`, 'probe', old.`probe`, 'tempo_limite', old.`tempo_limite`, 'afinidade', old.`afinidade`, 'drenagem', old.`drenagem`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'porta', new.`porta`, 'protocolo', new.`protocolo`, 'probe', new.`probe`, 'tempo_limite', new.`tempo_limite`, 'afinidade', new.`afinidade`, 'drenagem', new.`drenagem`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'porta', old.`porta`, 'protocolo', old.`protocolo`, 'probe', old.`probe`, 'tempo_limite', old.`tempo_limite`, 'afinidade', old.`afinidade`, 'drenagem', old.`drenagem`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'porta', new.`porta`, 'protocolo', new.`protocolo`, 'probe', new.`probe`, 'tempo_limite', new.`tempo_limite`, 'afinidade', new.`afinidade`, 'drenagem', new.`drenagem`));

create table tb_azure__app_gateway__rec_probes (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.probes[].name',
  `host` text comment 'Host usado na checagem. Fonte: api-rest properties.probes[].properties.host',
  `caminho` text not null comment 'Caminho testado. Fonte: api-rest properties.probes[].properties.path',
  `intervalo` bigint not null comment 'Segundos entre checagens. Fonte: api-rest properties.probes[].properties.interval',
  `protocolo` text not null comment 'Http ou Https. Fonte: api-rest properties.probes[].properties.protocol',
  `tempo_limite` bigint not null comment 'Segundos até considerar a checagem perdida. Fonte: api-rest properties.probes[].properties.timeout',
  `limite_de_falhas` bigint not null comment 'Falhas seguidas até marcar o destino como fora. Fonte: api-rest properties.probes[].properties.unhealthyThreshold',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_probes_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_probes_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Checagem de saúde do destino';
create trigger tb_azure__app_gateway__rec_probes__ai after insert on tb_azure__app_gateway__rec_probes for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_probes', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'host', new.`host`, 'caminho', new.`caminho`, 'intervalo', new.`intervalo`, 'protocolo', new.`protocolo`, 'tempo_limite', new.`tempo_limite`, 'limite_de_falhas', new.`limite_de_falhas`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_probes__ad after delete on tb_azure__app_gateway__rec_probes for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_probes', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'host', old.`host`, 'caminho', old.`caminho`, 'intervalo', old.`intervalo`, 'protocolo', old.`protocolo`, 'tempo_limite', old.`tempo_limite`, 'limite_de_falhas', old.`limite_de_falhas`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_probes__au after update on tb_azure__app_gateway__rec_probes for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_probes', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'host', old.`host`, 'caminho', old.`caminho`, 'intervalo', old.`intervalo`, 'protocolo', old.`protocolo`, 'tempo_limite', old.`tempo_limite`, 'limite_de_falhas', old.`limite_de_falhas`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'host', new.`host`, 'caminho', new.`caminho`, 'intervalo', new.`intervalo`, 'protocolo', new.`protocolo`, 'tempo_limite', new.`tempo_limite`, 'limite_de_falhas', new.`limite_de_falhas`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'host', old.`host`, 'caminho', old.`caminho`, 'intervalo', old.`intervalo`, 'protocolo', old.`protocolo`, 'tempo_limite', old.`tempo_limite`, 'limite_de_falhas', old.`limite_de_falhas`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'host', new.`host`, 'caminho', new.`caminho`, 'intervalo', new.`intervalo`, 'protocolo', new.`protocolo`, 'tempo_limite', new.`tempo_limite`, 'limite_de_falhas', new.`limite_de_falhas`));

create table tb_azure__app_gateway__rec_certificados (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.sslCertificates[].name',
  `referencia_cofre` text comment 'Endereço no Key Vault, nunca o conteúdo. Fonte: api-rest properties.sslCertificates[].properties.keyVaultSecretId',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_certificados_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_certificados_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Certificado instalado no gateway';
create trigger tb_azure__app_gateway__rec_certificados__ai after insert on tb_azure__app_gateway__rec_certificados for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_certificados', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'referencia_cofre', new.`referencia_cofre`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_certificados__ad after delete on tb_azure__app_gateway__rec_certificados for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_certificados', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'referencia_cofre', old.`referencia_cofre`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_certificados__au after update on tb_azure__app_gateway__rec_certificados for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_certificados', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'referencia_cofre', old.`referencia_cofre`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'referencia_cofre', new.`referencia_cofre`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'referencia_cofre', old.`referencia_cofre`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'referencia_cofre', new.`referencia_cofre`));

create table tb_azure__app_gateway__rec_mapas_de_caminhos (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.urlPathMaps[].name',
  `destino_padrao` text comment 'Backend pool dos caminhos sem regra própria. Fonte: api-rest properties.urlPathMaps[].properties.defaultBackendAddressPool',
  `configuracao_padrao` text comment 'Configuração HTTP dos caminhos sem regra própria. Fonte: api-rest properties.urlPathMaps[].properties.defaultBackendHttpSettings',
  `rotas` json not null comment 'Caminhos, com destino e configuração de cada um. Fonte: api-rest properties.urlPathMaps[].properties.pathRules',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_mapas_de_caminhos_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_mapas_de_caminhos_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Divide um endereço por caminho, cada um com o seu destino';
create trigger tb_azure__app_gateway__rec_mapas_de_caminhos__ai after insert on tb_azure__app_gateway__rec_mapas_de_caminhos for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_mapas_de_caminhos', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'destino_padrao', new.`destino_padrao`, 'configuracao_padrao', new.`configuracao_padrao`, 'rotas', new.`rotas`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_mapas_de_caminhos__ad after delete on tb_azure__app_gateway__rec_mapas_de_caminhos for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_mapas_de_caminhos', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'destino_padrao', old.`destino_padrao`, 'configuracao_padrao', old.`configuracao_padrao`, 'rotas', old.`rotas`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_mapas_de_caminhos__au after update on tb_azure__app_gateway__rec_mapas_de_caminhos for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_mapas_de_caminhos', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'destino_padrao', old.`destino_padrao`, 'configuracao_padrao', old.`configuracao_padrao`, 'rotas', old.`rotas`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'destino_padrao', new.`destino_padrao`, 'configuracao_padrao', new.`configuracao_padrao`, 'rotas', new.`rotas`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'destino_padrao', old.`destino_padrao`, 'configuracao_padrao', old.`configuracao_padrao`, 'rotas', old.`rotas`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'destino_padrao', new.`destino_padrao`, 'configuracao_padrao', new.`configuracao_padrao`, 'rotas', new.`rotas`));

create table tb_azure__app_gateway__rec_redirecionamentos (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.redirectConfigurations[].name',
  `tipo` text not null comment 'Permanent, Found, SeeOther ou Temporary. Fonte: api-rest properties.redirectConfigurations[].properties.redirectType',
  `listener_de_destino` text comment 'Destino, quando é outro listener do gateway. Fonte: api-rest properties.redirectConfigurations[].properties.targetListener',
  `url_de_destino` text comment 'Destino, quando é um endereço externo. Fonte: api-rest properties.redirectConfigurations[].properties.targetUrl',
  `manter_caminho` boolean comment 'Leva o caminho original. Fonte: api-rest properties.redirectConfigurations[].properties.includePath',
  `manter_parametros` boolean comment 'Leva os parâmetros originais. Fonte: api-rest properties.redirectConfigurations[].properties.includeQueryString',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_redirecionamentos_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_redirecionamentos_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Leva quem acessa para outro endereço';
create trigger tb_azure__app_gateway__rec_redirecionamentos__ai after insert on tb_azure__app_gateway__rec_redirecionamentos for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_redirecionamentos', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'listener_de_destino', new.`listener_de_destino`, 'url_de_destino', new.`url_de_destino`, 'manter_caminho', new.`manter_caminho`, 'manter_parametros', new.`manter_parametros`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_redirecionamentos__ad after delete on tb_azure__app_gateway__rec_redirecionamentos for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_redirecionamentos', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'listener_de_destino', old.`listener_de_destino`, 'url_de_destino', old.`url_de_destino`, 'manter_caminho', old.`manter_caminho`, 'manter_parametros', old.`manter_parametros`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_redirecionamentos__au after update on tb_azure__app_gateway__rec_redirecionamentos for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_redirecionamentos', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'listener_de_destino', old.`listener_de_destino`, 'url_de_destino', old.`url_de_destino`, 'manter_caminho', old.`manter_caminho`, 'manter_parametros', old.`manter_parametros`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'listener_de_destino', new.`listener_de_destino`, 'url_de_destino', new.`url_de_destino`, 'manter_caminho', new.`manter_caminho`, 'manter_parametros', new.`manter_parametros`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'tipo', old.`tipo`, 'listener_de_destino', old.`listener_de_destino`, 'url_de_destino', old.`url_de_destino`, 'manter_caminho', old.`manter_caminho`, 'manter_parametros', old.`manter_parametros`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'tipo', new.`tipo`, 'listener_de_destino', new.`listener_de_destino`, 'url_de_destino', new.`url_de_destino`, 'manter_caminho', new.`manter_caminho`, 'manter_parametros', new.`manter_parametros`));

create table tb_azure__app_gateway__rec_conjuntos_de_reescrita (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.rewriteRuleSets[].name',
  `regras_de_reescrita` json not null comment 'Ordem, condições e ações de cada reescrita. Fonte: api-rest properties.rewriteRuleSets[].properties.rewriteRules',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_conjuntos_de_reescrita_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_conjuntos_de_reescrita_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Mudanças de cabeçalho ou URL aplicadas na passagem';
create trigger tb_azure__app_gateway__rec_conjuntos_de_reescrita__ai after insert on tb_azure__app_gateway__rec_conjuntos_de_reescrita for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_conjuntos_de_reescrita', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'regras_de_reescrita', new.`regras_de_reescrita`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_conjuntos_de_reescrita__ad after delete on tb_azure__app_gateway__rec_conjuntos_de_reescrita for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_conjuntos_de_reescrita', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'regras_de_reescrita', old.`regras_de_reescrita`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_conjuntos_de_reescrita__au after update on tb_azure__app_gateway__rec_conjuntos_de_reescrita for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_conjuntos_de_reescrita', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'regras_de_reescrita', old.`regras_de_reescrita`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'regras_de_reescrita', new.`regras_de_reescrita`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'regras_de_reescrita', old.`regras_de_reescrita`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'regras_de_reescrita', new.`regras_de_reescrita`));

create table tb_azure__app_gateway__rec_portas_de_entrada (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.frontendPorts[].name',
  `porta` bigint not null comment 'Número da porta. Fonte: api-rest properties.frontendPorts[].properties.port',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_portas_de_entrada_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_portas_de_entrada_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Porta em que o gateway escuta';
create trigger tb_azure__app_gateway__rec_portas_de_entrada__ai after insert on tb_azure__app_gateway__rec_portas_de_entrada for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_portas_de_entrada', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'porta', new.`porta`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_portas_de_entrada__ad after delete on tb_azure__app_gateway__rec_portas_de_entrada for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_portas_de_entrada', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'porta', old.`porta`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_portas_de_entrada__au after update on tb_azure__app_gateway__rec_portas_de_entrada for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_portas_de_entrada', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'porta', old.`porta`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'porta', new.`porta`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'porta', old.`porta`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'porta', new.`porta`));

create table tb_azure__app_gateway__rec_ips_de_entrada (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.frontendIPConfigurations[].name',
  `ip_privado` text comment 'IP privado, quando fixo. Fonte: api-rest properties.frontendIPConfigurations[].properties.privateIPAddress',
  `alocacao` text comment 'Static ou Dynamic. Fonte: api-rest properties.frontendIPConfigurations[].properties.privateIPAllocationMethod',
  `ip_publico` text comment 'Recurso da tecnologia ip-publico. Fonte: api-rest properties.frontendIPConfigurations[].properties.publicIPAddress',
  `subnet` text comment 'Subnet da tecnologia vnet, quando o IP é privado. Fonte: api-rest properties.frontendIPConfigurations[].properties.subnet',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_ips_de_entrada_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_ips_de_entrada_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'IP público ou privado em que o gateway atende';
create trigger tb_azure__app_gateway__rec_ips_de_entrada__ai after insert on tb_azure__app_gateway__rec_ips_de_entrada for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_ips_de_entrada', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'ip_privado', new.`ip_privado`, 'alocacao', new.`alocacao`, 'ip_publico', new.`ip_publico`, 'subnet', new.`subnet`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_ips_de_entrada__ad after delete on tb_azure__app_gateway__rec_ips_de_entrada for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_ips_de_entrada', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'ip_privado', old.`ip_privado`, 'alocacao', old.`alocacao`, 'ip_publico', old.`ip_publico`, 'subnet', old.`subnet`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_ips_de_entrada__au after update on tb_azure__app_gateway__rec_ips_de_entrada for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_ips_de_entrada', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'ip_privado', old.`ip_privado`, 'alocacao', old.`alocacao`, 'ip_publico', old.`ip_publico`, 'subnet', old.`subnet`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'ip_privado', new.`ip_privado`, 'alocacao', new.`alocacao`, 'ip_publico', new.`ip_publico`, 'subnet', new.`subnet`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'ip_privado', old.`ip_privado`, 'alocacao', old.`alocacao`, 'ip_publico', old.`ip_publico`, 'subnet', old.`subnet`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'ip_privado', new.`ip_privado`, 'alocacao', new.`alocacao`, 'ip_publico', new.`ip_publico`, 'subnet', new.`subnet`));

create table tb_azure__app_gateway__rec_ips_do_gateway (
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
  `nome` text not null comment 'Nome dentro do gateway. Fonte: api-rest properties.gatewayIPConfigurations[].name',
  `subnet` text not null comment 'Subnet da tecnologia vnet. Fonte: api-rest properties.gatewayIPConfigurations[].properties.subnet',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__app_gateway__rec_ips_do_gateway_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint tb_azure__app_gateway__rec_ips_do_gateway_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__app_gateway (id_recurso)
) comment 'Liga o gateway à subnet em que ele vive';
create trigger tb_azure__app_gateway__rec_ips_do_gateway__ai after insert on tb_azure__app_gateway__rec_ips_do_gateway for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_ips_do_gateway', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'subnet', new.`subnet`), utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_ips_do_gateway__ad after delete on tb_azure__app_gateway__rec_ips_do_gateway for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__app_gateway__rec_ips_do_gateway', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'subnet', old.`subnet`), null, utc_timestamp(6));
create trigger tb_azure__app_gateway__rec_ips_do_gateway__au after update on tb_azure__app_gateway__rec_ips_do_gateway for each row
  insert into tb_azure__app_gateway__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__app_gateway__rec_ips_do_gateway', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'subnet', old.`subnet`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'subnet', new.`subnet`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'subnet', old.`subnet`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'subnet', new.`subnet`));
