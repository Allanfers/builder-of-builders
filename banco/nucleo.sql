-- Tabelas que valem para todas as tecnologias. Escritas à mão; as das tecnologias são geradas.
-- INFERIDO INF-BAN-02: o banco real já existe e pode ter outros nomes. Cruzar antes de usar.

create table catalogo_dominios (
  nome text primary key,
  tipo text not null check (tipo in ('cloud', 'funcao')),
  dono text not null,
  status text not null
);

create table catalogo_tecnologias (
  dominio text not null references catalogo_dominios,
  nome text not null,
  status text not null check (status in ('a_confirmar', 'planejada', 'em_construcao', 'habilitada')),
  limite text not null,
  primary key (dominio, nome)
);

create table catalogo_capacidades (
  dominio text not null,
  tecnologia text not null,
  nome text not null,
  status text not null check (status in ('a_confirmar', 'planejada', 'em_construcao', 'habilitada')),
  tipo text not null,
  intencao text not null,
  role text,
  primary key (dominio, tecnologia, nome),
  foreign key (dominio, tecnologia) references catalogo_tecnologias
);

-- Uma linha por execução de capacidade: quem pediu, com que dados e no que deu (B0-14 e B0-27)
create table execucoes (
  id text primary key,
  dominio text not null,
  tecnologia text not null,
  capacidade text not null,
  id_recurso text not null,
  solicitante text not null check (solicitante <> ''),
  informado_por text,
  inicio timestamptz not null,
  fim timestamptz not null,
  resultado text not null check (resultado in ('em_andamento', 'aplicado', 'sem_mudanca', 'desfeito', 'recusado')),
  motivo text,
  entradas jsonb not null,
  mudancas jsonb not null,
  copia_de_antes jsonb,
  foreign key (dominio, tecnologia, capacidade) references catalogo_capacidades
);

-- O que deveria existir: gravado depois de uma execução conferida (B0-02)
create table declarado (
  tabela text not null,
  id_recurso text not null,
  campo text not null,
  valor jsonb,
  execucao text references execucoes,
  desde timestamptz not null default now(),
  primary key (tabela, id_recurso, campo)
);

-- O que está diferente do declarado
create table desvios (
  id bigint generated always as identity primary key,
  tabela text not null,
  id_recurso text not null,
  tipo text not null check (tipo in ('alterado', 'removido', 'criado_por_fora')),
  campo text,
  declarado jsonb,
  encontrado jsonb,
  visto_em timestamptz not null,
  resolvido_em timestamptz
);
create unique index desvios_abertos on desvios (tabela, id_recurso, coalesce(campo, '')) where resolvido_em is null;

-- Toda mudança em qualquer tabela de recurso, no mesmo formato (B0-14)
create table historico (
  id bigint generated always as identity primary key,
  tabela text not null,
  id_recurso text not null,
  acao text not null,
  antes jsonb,
  depois jsonb,
  quando timestamptz not null default now()
);
create index historico_recurso on historico (id_recurso, quando);

create function gravar_historico() returns trigger language plpgsql as $$
declare
  ignorar text[] := array['visto_por_ultimo', 'status_drift'];
begin
  if tg_op = 'UPDATE' and to_jsonb(old) - ignorar = to_jsonb(new) - ignorar then
    return new;
  end if;
  insert into historico (tabela, id_recurso, acao, antes, depois)
  values (tg_table_name, coalesce(new.id_recurso, old.id_recurso), lower(tg_op),
          case when tg_op <> 'INSERT' then to_jsonb(old) end, case when tg_op <> 'DELETE' then to_jsonb(new) end);
  return coalesce(new, old);
end $$;
