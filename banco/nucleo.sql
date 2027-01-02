-- Tabelas que não pertencem a uma tecnologia. Escritas à mão; as outras são geradas das definições.
-- INFERIDO INF-BAN-02: o banco real já existe e pode ter outros nomes. Cruzar antes de usar.

create table tb_base__catalogo_dominios (
  nome varchar(64) primary key,
  tipo varchar(16) not null check (tipo in ('cloud', 'funcao')),
  dono text not null,
  status varchar(32) not null
);

create table tb_base__catalogo_tecnologias (
  dominio varchar(64) not null,
  nome varchar(64) not null,
  status varchar(32) not null check (status in ('a_confirmar', 'planejada', 'em_construcao', 'habilitada')),
  limite text not null,
  primary key (dominio, nome),
  foreign key (dominio) references tb_base__catalogo_dominios (nome)
);

create table tb_base__catalogo_capacidades (
  dominio varchar(64) not null,
  tecnologia varchar(64) not null,
  nome varchar(64) not null,
  status varchar(32) not null check (status in ('a_confirmar', 'planejada', 'em_construcao', 'habilitada')),
  tipo varchar(32) not null,
  intencao text not null,
  role varchar(200),
  primary key (dominio, tecnologia, nome),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome)
);

-- O que está no AWX e no portal. O contrato é o da versão publicada, e é dele que o portal monta o formulário.
create table tb_base__catalogo_publicacoes (
  dominio varchar(64) not null,
  tecnologia varchar(64) not null,
  capacidade varchar(64) not null,
  versao char(40) not null comment 'Commit do Git',
  contrato json not null,
  modelo_awx int unsigned not null,
  fluxo_awx int unsigned not null,
  publicado_em datetime(6) not null comment 'Em UTC',
  primary key (dominio, tecnologia, capacidade),
  foreign key (dominio, tecnologia, capacidade) references tb_base__catalogo_capacidades (dominio, tecnologia, nome)
);

-- Pedidos feitos no portal. A execução de cada um fica na tabela base_execucoes da tecnologia.
create table tb_portal__pedidos (
  id int unsigned auto_increment primary key,
  capacidade varchar(200) not null,
  solicitante varchar(80) not null,
  informado_por varchar(80) not null default '',
  entradas json not null,
  fluxo_awx int unsigned null,
  estado varchar(20) not null default 'enviando',
  erro varchar(500) not null default '',
  criado_em timestamp not null default current_timestamp,
  atualizado_em timestamp not null default current_timestamp on update current_timestamp,
  index por_estado (estado)
);
