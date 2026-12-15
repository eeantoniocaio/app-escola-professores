-- Migration: 20260814100000_projetos_cor_capa.sql
-- Módulo Projetos da Escola - Sprint P2.2.1 (Persistência da Cor da Capa)

-- 1. Adicionar coluna cor_capa na tabela public.projetos (Aditivo / Não Destrutivo)
ALTER TABLE public.projetos
ADD COLUMN IF NOT EXISTS cor_capa text;

-- 2. Migração dos Dados Existentes de capa_url para cor_capa
-- Transfere códigos hexadecimais salvos anteriormente em capa_url para cor_capa
UPDATE public.projetos
SET cor_capa = UPPER(TRIM(capa_url))
WHERE capa_url IS NOT NULL
  AND (
    capa_url ~* '^#[0-9A-Fa-f]{6}$'
    OR LOWER(TRIM(capa_url)) IN (
      '#2563eb', '#3b82f6', '#1e3a8a',
      '#16a34a', '#0d9488', '#059669',
      '#eab308', '#d97706', '#ca8a04',
      '#ea580c', '#f97316', '#c2410c',
      '#dc2626', '#881337', '#ec4899',
      '#8b5cf6', '#6d28d9', '#a855f7',
      '#06b6d4', '#14b8a6', '#0f766e',
      '#64748b', '#334155', '#78350f',
      '#a16207', '#1e293b'
    )
  );

-- 3. Limpar valores hexadecimais do campo capa_url mantendo URLs de imagens legítimas
UPDATE public.projetos
SET capa_url = NULL
WHERE capa_url IS NOT NULL
  AND (
    capa_url ~* '^#[0-9A-Fa-f]{6}$'
    OR LOWER(TRIM(capa_url)) IN (
      '#2563eb', '#3b82f6', '#1e3a8a',
      '#16a34a', '#0d9488', '#059669',
      '#eab308', '#d97706', '#ca8a04',
      '#ea580c', '#f97316', '#c2410c',
      '#dc2626', '#881337', '#ec4899',
      '#8b5cf6', '#6d28d9', '#a855f7',
      '#06b6d4', '#14b8a6', '#0f766e',
      '#64748b', '#334155', '#78350f',
      '#a16207', '#1e293b'
    )
  );

-- 4. Criar a Constraint de Validação PostgreSQL para cor_capa
-- Permite NULL (projetos sem cor definida) ou apenas os valores hexadecimais da paleta oficial
ALTER TABLE public.projetos DROP CONSTRAINT IF EXISTS chk_projetos_cor_capa;
ALTER TABLE public.projetos ADD CONSTRAINT chk_projetos_cor_capa CHECK (
  cor_capa IS NULL OR UPPER(TRIM(cor_capa)) IN (
    '#2563EB', '#3B82F6', '#1E3A8A',
    '#16A34A', '#0D9488', '#059669',
    '#EAB308', '#D97706', '#CA8A04',
    '#EA580C', '#F97316', '#C2410C',
    '#DC2626', '#881337', '#EC4899',
    '#8B5CF6', '#6D28D9', '#A855F7',
    '#06B6D4', '#14B8A6', '#0F766E',
    '#64748B', '#334155', '#78350F',
    '#A16207', '#1E293B'
  )
);
